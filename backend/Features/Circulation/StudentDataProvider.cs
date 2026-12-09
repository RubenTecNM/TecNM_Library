using System.Globalization;
using System.Text.RegularExpressions;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Circulation;

public interface IStudentDataProvider
{
    Task<StudentDataDto?> GetByMatriculaAsync(string matricula);
    Task<StudentDataDto?> SearchAsync(string query);
}

public sealed partial class MockStudentDataProvider : IStudentDataProvider
{
    private sealed record ExternalBorrowerRecord(
        string Identificador,
        string NombreCompleto,
        string CorreoInstitucional
    );

    // Simulación de la BD externa: únicamente Identificador, Nombre completo y Correo institucional
    private static readonly ExternalBorrowerRecord[] ExternalDirectory =
    [
        // Alumnos (correo empieza con su Identificador)
        new("I23050333", "Carlos Eduardo Hernández López", "I23050333@monclova.tecnm.mx"),
        new("G24050112", "Valeria Fernanda Castillo Morales", "G24050112@monclova.tecnm.mx"),
        new("N22050276", "Sofía Guadalupe Martínez Garza", "N22050276@monclova.tecnm.mx"),
        new("H21050010", "Diego Alejandro Ramírez Flores", "H21050010@monclova.tecnm.mx"),
        new("E25050040", "Andrea Lizeth Villarreal Soto", "E25050040@monclova.tecnm.mx"),
        new("M20050199", "Luis Fernando Morales Ruiz", "M20050199@monclova.tecnm.mx"),
        new("X23050001", "Jorge Alberto Garza Ríos", "X23050001@monclova.tecnm.mx"),
        new("I19050088", "Lucía Fernanda Castillo Ríos", "I19050088@monclova.tecnm.mx"),

        // Personal (correo NO empieza con su Identificador)
        new("EMP-0412", "Rubén Rodríguez Ramírez", "ruben.rr@monclova.tecnm.mx"),
        new("DOC-ISC-014", "Ing. Roberto Carlos Garza Villarreal", "roberto.garza@monclova.tecnm.mx"),
        new("DOC-IND-008", "M.C. Patricia Elena Morales Ruiz", "patricia.morales@monclova.tecnm.mx"),
        new("ADM-DIR-001", "Ing. Raúl Alejandro Morales Castro", "direccion@monclova.tecnm.mx"),
        new("ADM-ESC-003", "Lic. Laura Beatriz Sánchez Ortiz", "laura.sanchez@monclova.tecnm.mx"),
        new("INT-MNT-005", "Juan Manuel Rodríguez Pérez", "juan.rodriguez@monclova.tecnm.mx"),
    ];

    public Task<StudentDataDto?> GetByMatriculaAsync(string matricula) => SearchAsync(matricula);

    public Task<StudentDataDto?> SearchAsync(string query)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return Task.FromResult<StudentDataDto?>(null);
        }

        var clean = query.Trim();
        var normalizedQuery = BookService.NormalizeSearchText(clean);

        var exact = ExternalDirectory.FirstOrDefault(item =>
            string.Equals(item.Identificador, clean, StringComparison.OrdinalIgnoreCase)
            || string.Equals(item.CorreoInstitucional, clean, StringComparison.OrdinalIgnoreCase));

        if (exact is not null)
        {
            return Task.FromResult<StudentDataDto?>(
                BuildStudentDataDto(exact.Identificador, exact.NombreCompleto, exact.CorreoInstitucional));
        }

        var tokens = normalizedQuery.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        var partial = ExternalDirectory.FirstOrDefault(item =>
        {
            if (item.Identificador.Contains(clean, StringComparison.OrdinalIgnoreCase)
                || item.CorreoInstitucional.Contains(clean, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }

            var normalizedName = BookService.NormalizeSearchText(item.NombreCompleto);
            if (normalizedName.Contains(normalizedQuery, StringComparison.Ordinal))
            {
                return true;
            }

            return tokens.Length > 1 && tokens.All(token => normalizedName.Contains(token, StringComparison.Ordinal));
        });

        if (partial is not null)
        {
            return Task.FromResult<StudentDataDto?>(
                BuildStudentDataDto(partial.Identificador, partial.NombreCompleto, partial.CorreoInstitucional));
        }

        // Si escriben una matrícula nueva con formato 1 letra + 8 dígitos (ej. I24050123)
        var upper = clean.ToUpperInvariant();
        if (StudentMatriculaRegex().IsMatch(upper))
        {
            return Task.FromResult<StudentDataDto?>(
                BuildStudentDataDto(upper, $"Alumno TecNM ({upper})", $"{upper}@monclova.tecnm.mx"));
        }

        return Task.FromResult<StudentDataDto?>(null);
    }

    public static StudentDataDto BuildStudentDataDto(
        string identificador,
        string nombreCompleto,
        string correoInstitucional,
        int prestamosActivos = 0,
        DateTime? nowLocal = null)
    {
        var id = identificador.Trim();
        var correo = correoInstitucional.Trim();
        var isStudent = !string.IsNullOrEmpty(id)
            && !string.IsNullOrEmpty(correo)
            && correo.StartsWith(id, StringComparison.OrdinalIgnoreCase);

        var tipo = isStudent ? "Alumno" : "Personal";
        var turno = CalculateShift(nowLocal ?? DateTime.Now);

        if (!isStudent)
        {
            return new StudentDataDto(
                Matricula: id,
                Nombre: nombreCompleto.Trim(),
                Carrera: "N/A",
                Semestre: "N/A",
                Tipo: tipo,
                Correo: correo,
                Turno: turno,
                PrestamosActivos: prestamosActivos,
                AreaDepartamento: "N/A"
            );
        }

        var carrera = CalculateCareerFromMatricula(id);
        var semestre = CalculateSemesterFromMatricula(id, (nowLocal ?? DateTime.Now).Year);

        return new StudentDataDto(
            Matricula: id,
            Nombre: nombreCompleto.Trim(),
            Carrera: carrera,
            Semestre: semestre,
            Tipo: tipo,
            Correo: correo,
            Turno: turno,
            PrestamosActivos: prestamosActivos,
            AreaDepartamento: "N/A"
        );
    }

    public static string CalculateCareerFromMatricula(string matricula)
    {
        if (string.IsNullOrWhiteSpace(matricula))
        {
            return "Ingeniería Mecatrónica";
        }

        return char.ToUpperInvariant(matricula.Trim()[0]) switch
        {
            'I' => "Ingeniería Informática",
            'G' => "Ingeniería en Gestión Empresarial",
            'N' => "Ingeniería Industrial",
            'H' => "Ingeniería en Energías Renovables",
            'E' => "Ingeniería Electrónica",
            'M' => "Ingeniería Mecánica",
            _ => "Ingeniería Mecatrónica"
        };
    }

    public static string CalculateSemesterFromMatricula(string matricula, int currentYear)
    {
        var clean = matricula.Trim();
        if (clean.Length < 3
            || !int.TryParse(clean.AsSpan(1, 2), NumberStyles.None, CultureInfo.InvariantCulture, out var twoDigitYear))
        {
            return "1er semestre";
        }

        var entryYear = 2000 + twoDigitYear;
        var semester = (currentYear - entryYear) * 2 + 1;

        if (semester > 12)
        {
            return "Egresado";
        }

        if (semester <= 1)
        {
            return "1er semestre";
        }

        return semester switch
        {
            2 => "2do semestre",
            3 => "3er semestre",
            4 => "4to semestre",
            5 => "5to semestre",
            6 => "6to semestre",
            7 => "7mo semestre",
            8 => "8vo semestre",
            9 => "9no semestre",
            10 => "10mo semestre",
            11 => "11vo semestre",
            12 => "12vo semestre",
            _ => $"{semester} semestre"
        };
    }

    public static string CalculateShift(DateTime localNow)
    {
        // 07:00 AM a 14:59 PM -> Matutino; 15:00 PM a 22:00 PM -> Vespertino
        return localNow.Hour is >= 7 and <= 14 ? "Matutino" : "Vespertino";
    }

    [GeneratedRegex(@"^[A-Z]\d{8}$")]
    private static partial Regex StudentMatriculaRegex();
}
