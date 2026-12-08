using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using Npgsql;

namespace TecNM.Api.Features.Backups;

public sealed class BackupService
{
    private static readonly Regex SafeFilenameRegex = new(@"^[a-zA-Z0-9._-]+\.sql\.gz$", RegexOptions.Compiled);
    private static readonly Regex SlugCleanupRegex = new(@"[^a-z0-9]+", RegexOptions.Compiled);
    private static readonly HashSet<string> ValidFrequencies = new(StringComparer.OrdinalIgnoreCase)
    {
        "Diario", "Semanal", "Mensual"
    };
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        PropertyNameCaseInsensitive = true
    };

    private readonly string _backupDir;
    private readonly string _stateFilePath;
    private readonly string _connectionString;
    private readonly SemaphoreSlim _mutex = new(1, 1);

    public BackupService(IConfiguration configuration)
    {
        _connectionString = configuration.GetConnectionString("DefaultConnection")
            ?? throw new InvalidOperationException("Falta ConnectionStrings__DefaultConnection.");

        _backupDir = Path.GetFullPath(
            string.IsNullOrWhiteSpace(configuration["Backups:Directory"])
                ? "/backups"
                : configuration["Backups:Directory"]!);

        Directory.CreateDirectory(_backupDir);
        _stateFilePath = Path.Combine(_backupDir, "backups-state.json");
    }

    public async Task<BackupOverviewDto> GetOverviewAsync(CancellationToken ct = default)
    {
        await _mutex.WaitAsync(ct);
        try
        {
            var state = LoadStateUnlocked();
            var records = BuildRecordsUnlocked(state);
            var totalBytes = records.Sum(r => r.SizeBytes);

            return new BackupOverviewDto(
                LastBackupAtUtc: records.Count > 0 ? records[0].CreatedAtUtc : null,
                TotalBackups: records.Count,
                TotalSizeBytes: totalBytes,
                Schedule: new BackupScheduleDto(state.Schedule.Enabled, state.Schedule.Frequency, state.Schedule.Time),
                Backups: records);
        }
        finally
        {
            _mutex.Release();
        }
    }

    public async Task<BackupRecordDto> CreateBackupAsync(string type, string? note, CancellationToken ct = default)
    {
        await _mutex.WaitAsync(ct);
        try
        {
            var csb = new NpgsqlConnectionStringBuilder(_connectionString);
            var nowUtc = DateTime.UtcNow;
            var slug = BuildSlug(note);
            var suffix = string.IsNullOrEmpty(slug)
                ? (type == "Automático" ? "auto" : "manual")
                : slug;
            var filename = $"backup_tecnm_{nowUtc:yyyy_MM_dd_HHmmss}_{suffix}.sql.gz";
            var finalPath = Path.Combine(_backupDir, filename);
            var tempPath = finalPath + ".tmp";

            var psi = BuildPgToolProcess("pg_dump", csb);
            psi.ArgumentList.Add("--clean");
            psi.ArgumentList.Add("--if-exists");
            psi.ArgumentList.Add("--no-owner");
            psi.ArgumentList.Add("--no-privileges");
            psi.ArgumentList.Add("--format=plain");
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;

            try
            {
                using var process = Process.Start(psi)
                    ?? throw new InvalidOperationException("No se pudo iniciar pg_dump.");

                var stderrTask = process.StandardError.ReadToEndAsync(ct);

                await using (var fileStream = File.Create(tempPath))
                await using (var gzipStream = new GZipStream(fileStream, CompressionLevel.Optimal))
                {
                    await process.StandardOutput.BaseStream.CopyToAsync(gzipStream, ct);
                }

                await process.WaitForExitAsync(ct);
                var stderr = await stderrTask;

                if (process.ExitCode != 0)
                {
                    throw new InvalidOperationException(
                        $"pg_dump falló (código {process.ExitCode}): {stderr.Trim()}");
                }

                File.Move(tempPath, finalPath, overwrite: true);
            }
            catch
            {
                if (File.Exists(tempPath)) File.Delete(tempPath);
                throw;
            }

            var info = new FileInfo(finalPath);
            var state = LoadStateUnlocked();
            state.Entries[filename] = new BackupEntryMeta
            {
                Type = type,
                Note = string.IsNullOrWhiteSpace(note) ? null : note.Trim(),
                CreatedAtUtc = info.CreationTimeUtc
            };
            SaveStateUnlocked(state);

            return new BackupRecordDto(
                Filename: filename,
                CreatedAtUtc: info.CreationTimeUtc,
                Type: type,
                SizeBytes: info.Length,
                Status: "Completado",
                Note: state.Entries[filename].Note);
        }
        finally
        {
            _mutex.Release();
        }
    }

    public string? ResolveExistingBackupPath(string filename)
    {
        if (string.IsNullOrWhiteSpace(filename)
            || !SafeFilenameRegex.IsMatch(filename)
            || Path.GetFileName(filename) != filename)
        {
            return null;
        }

        var fullPath = Path.GetFullPath(Path.Combine(_backupDir, filename));
        if (!fullPath.StartsWith(_backupDir + Path.DirectorySeparatorChar, StringComparison.Ordinal))
        {
            return null;
        }

        return File.Exists(fullPath) ? fullPath : null;
    }

    public async Task<bool> DeleteBackupAsync(string filename, CancellationToken ct = default)
    {
        await _mutex.WaitAsync(ct);
        try
        {
            var path = ResolveExistingBackupPath(filename);
            if (path is null) return false;

            File.Delete(path);
            var state = LoadStateUnlocked();
            if (state.Entries.Remove(filename))
            {
                SaveStateUnlocked(state);
            }
            return true;
        }
        finally
        {
            _mutex.Release();
        }
    }

    public async Task RestoreBackupAsync(string filename, CancellationToken ct = default)
    {
        await _mutex.WaitAsync(ct);
        try
        {
            var path = ResolveExistingBackupPath(filename)
                ?? throw new FileNotFoundException("Archivo de respaldo no encontrado.", filename);

            var csb = new NpgsqlConnectionStringBuilder(_connectionString);
            var tempSqlPath = Path.Combine(Path.GetTempPath(), $"tecnm_restore_{Guid.NewGuid():N}.sql");

            try
            {
                await using (var outStream = File.Create(tempSqlPath))
                await using (var headerWriter = new StreamWriter(outStream, new UTF8Encoding(false), leaveOpen: true))
                {
                    await headerWriter.WriteLineAsync("DROP SCHEMA IF EXISTS public CASCADE;");
                    await headerWriter.WriteLineAsync("CREATE SCHEMA public;");
                    await headerWriter.FlushAsync(ct);

                    await using var fileStream = File.OpenRead(path);
                    await using var gzipStream = new GZipStream(fileStream, CompressionMode.Decompress);
                    await gzipStream.CopyToAsync(outStream, ct);
                }

                // Cierra conexiones activas a la BD para evitar bloqueos durante la restauración
                await using (var conn = new NpgsqlConnection(_connectionString))
                {
                    await conn.OpenAsync(ct);
                    await using var cmd = new NpgsqlCommand(
                        "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = current_database() AND pid <> pg_backend_pid();",
                        conn);
                    await cmd.ExecuteNonQueryAsync(ct);
                }
                NpgsqlConnection.ClearAllPools();

                var psi = BuildPgToolProcess("psql", csb);
                psi.ArgumentList.Add("-v");
                psi.ArgumentList.Add("ON_ERROR_STOP=1");
                psi.ArgumentList.Add("--single-transaction");
                psi.ArgumentList.Add("-f");
                psi.ArgumentList.Add(tempSqlPath);
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;

                using var process = Process.Start(psi)
                    ?? throw new InvalidOperationException("No se pudo iniciar psql.");

                var stdoutTask = process.StandardOutput.ReadToEndAsync(ct);
                var stderrTask = process.StandardError.ReadToEndAsync(ct);

                await process.WaitForExitAsync(ct);
                _ = await stdoutTask;
                var stderr = await stderrTask;

                NpgsqlConnection.ClearAllPools();

                if (process.ExitCode != 0)
                {
                    throw new InvalidOperationException(
                        $"psql falló al restaurar (código {process.ExitCode}): {stderr.Trim()}");
                }
            }
            finally
            {
                if (File.Exists(tempSqlPath)) File.Delete(tempSqlPath);
            }
        }
        finally
        {
            _mutex.Release();
        }
    }

    public async Task<BackupScheduleDto> UpdateScheduleAsync(
        UpdateBackupScheduleRequest req,
        CancellationToken ct = default)
    {
        var frequency = req.Frequency?.Trim() ?? string.Empty;
        if (!ValidFrequencies.Contains(frequency))
        {
            throw new ArgumentException("Frecuencia inválida. Usa: Diario, Semanal o Mensual.");
        }

        var time = req.Time?.Trim() ?? string.Empty;
        if (!TryParseScheduleTime(time, out _))
        {
            throw new ArgumentException("Hora inválida. Usa formato como '03:00 AM' o '11:30 PM'.");
        }

        await _mutex.WaitAsync(ct);
        try
        {
            var state = LoadStateUnlocked();
            state.Schedule.Enabled = req.Enabled;
            state.Schedule.Frequency = frequency;
            state.Schedule.Time = time;
            SaveStateUnlocked(state);
            return new BackupScheduleDto(state.Schedule.Enabled, state.Schedule.Frequency, state.Schedule.Time);
        }
        finally
        {
            _mutex.Release();
        }
    }

    public async Task<bool> ShouldRunScheduledBackupAsync(DateTime nowLocal, CancellationToken ct = default)
    {
        await _mutex.WaitAsync(ct);
        try
        {
            var state = LoadStateUnlocked();
            if (!state.Schedule.Enabled) return false;
            if (!TryParseScheduleTime(state.Schedule.Time, out var targetTime)) return false;

            var todayKey = nowLocal.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            if (state.Schedule.LastAutoRunDate == todayKey) return false;

            var matchesDay = state.Schedule.Frequency switch
            {
                "Semanal" => nowLocal.DayOfWeek == DayOfWeek.Monday,
                "Mensual" => nowLocal.Day == 1,
                _ => true
            };

            if (!matchesDay) return false;

            var currentTod = nowLocal.TimeOfDay;
            return currentTod >= targetTime && currentTod < targetTime.Add(TimeSpan.FromMinutes(15));
        }
        finally
        {
            _mutex.Release();
        }
    }

    public async Task MarkScheduledRunCompletedAsync(DateTime nowLocal, CancellationToken ct = default)
    {
        await _mutex.WaitAsync(ct);
        try
        {
            var state = LoadStateUnlocked();
            state.Schedule.LastAutoRunDate = nowLocal.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            SaveStateUnlocked(state);
        }
        finally
        {
            _mutex.Release();
        }
    }

    private static ProcessStartInfo BuildPgToolProcess(string toolName, NpgsqlConnectionStringBuilder csb)
    {
        var psi = new ProcessStartInfo
        {
            FileName = toolName,
            UseShellExecute = false,
            CreateNoWindow = true
        };

        psi.ArgumentList.Add("-h");
        psi.ArgumentList.Add(csb.Host ?? "db");
        psi.ArgumentList.Add("-p");
        psi.ArgumentList.Add((csb.Port > 0 ? csb.Port : 5432).ToString(CultureInfo.InvariantCulture));
        psi.ArgumentList.Add("-U");
        psi.ArgumentList.Add(csb.Username ?? "postgres");
        psi.ArgumentList.Add("-d");
        psi.ArgumentList.Add(csb.Database ?? "postgres");

        if (!string.IsNullOrEmpty(csb.Password))
        {
            psi.Environment["PGPASSWORD"] = csb.Password;
        }

        return psi;
    }

    private static bool TryParseScheduleTime(string time, out TimeSpan result)
    {
        string[] formats = ["h:mm tt", "hh:mm tt", "H:mm", "HH:mm"];
        if (DateTime.TryParseExact(time, formats, CultureInfo.InvariantCulture, DateTimeStyles.None, out var parsed))
        {
            result = parsed.TimeOfDay;
            return true;
        }

        result = default;
        return false;
    }

    private static string BuildSlug(string? note)
    {
        if (string.IsNullOrWhiteSpace(note)) return string.Empty;

        var normalized = note.Trim().ToLowerInvariant().Normalize(NormalizationForm.FormD);
        var sb = new StringBuilder(normalized.Length);
        foreach (var c in normalized)
        {
            if (CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark)
            {
                sb.Append(c);
            }
        }

        var slug = SlugCleanupRegex.Replace(sb.ToString(), "_").Trim('_');
        return slug.Length > 24 ? slug[..24].TrimEnd('_') : slug;
    }

    private List<BackupRecordDto> BuildRecordsUnlocked(BackupState state)
    {
        if (!Directory.Exists(_backupDir)) return [];

        return Directory.EnumerateFiles(_backupDir, "*.sql.gz", SearchOption.TopDirectoryOnly)
            .Select(path =>
            {
                var info = new FileInfo(path);
                state.Entries.TryGetValue(info.Name, out var meta);
                return new BackupRecordDto(
                    Filename: info.Name,
                    CreatedAtUtc: meta?.CreatedAtUtc ?? info.LastWriteTimeUtc,
                    Type: meta?.Type ?? "Manual",
                    SizeBytes: info.Length,
                    Status: "Completado",
                    Note: meta?.Note);
            })
            .OrderByDescending(r => r.CreatedAtUtc)
            .ToList();
    }

    private BackupState LoadStateUnlocked()
    {
        if (!File.Exists(_stateFilePath)) return new BackupState();

        try
        {
            var json = File.ReadAllText(_stateFilePath);
            return JsonSerializer.Deserialize<BackupState>(json, JsonOptions) ?? new BackupState();
        }
        catch
        {
            return new BackupState();
        }
    }

    private void SaveStateUnlocked(BackupState state)
    {
        var tempPath = _stateFilePath + ".tmp";
        File.WriteAllText(tempPath, JsonSerializer.Serialize(state, JsonOptions));
        File.Move(tempPath, _stateFilePath, overwrite: true);
    }

    private sealed class BackupState
    {
        public ScheduleState Schedule { get; set; } = new();
        public Dictionary<string, BackupEntryMeta> Entries { get; set; } = new(StringComparer.Ordinal);
    }

    private sealed class ScheduleState
    {
        public bool Enabled { get; set; } = true;
        public string Frequency { get; set; } = "Diario";
        public string Time { get; set; } = "03:00 AM";
        public string? LastAutoRunDate { get; set; }
    }

    private sealed class BackupEntryMeta
    {
        public string Type { get; set; } = "Manual";
        public string? Note { get; set; }
        public DateTime CreatedAtUtc { get; set; }
    }
}
