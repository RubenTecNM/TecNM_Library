using System.Globalization;
using System.Text;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Data;

namespace TecNM.Api.Features.Books;

public interface IBookService
{
    Task<IReadOnlyList<BookDto>> GetBooksAsync(string? search, string? field, string? status, string? sortBy);
    Task<BookDto?> GetBookByIdAsync(int id);
    Task<BookMetricsDto> GetMetricsAsync();
    Task<NextFolioDto> GetNextAvailableFolioAsync();
    Task<(BookDto? Book, string? Error, bool IsConflict)> CreateBookAsync(CreateBookRequest req);
    Task<(BookDto? Book, string? Error, bool IsNotFound, bool IsConflict)> UpdateBookAsync(int id, UpdateBookRequest req);
    Task<(bool Updated, string? Error, bool IsNotFound, bool IsConflict)> UpdateStatusAsync(int id, UpdateBookStatusRequest req);
    Task<bool> SoftDeleteAsync(int id);
    Task<IReadOnlyList<ShelfDto>> GetShelvesAsync();
    Task<IReadOnlyList<ShelfRackDto>> GetShelfRacksAsync();
    Task<(ShelfRackDto? Rack, string? Error, bool IsConflict)> CreateShelfRackAsync(CreateShelfRequest req);
    Task<(ShelfRackDto? Rack, string? Error, bool IsNotFound, bool IsConflict)> UpdateShelfRackAsync(int rackNumber, UpdateShelfRequest req);
    Task<(bool Deleted, string? Error, bool IsNotFound)> DeleteShelfRackAsync(int rackNumber);
    Task<IReadOnlyList<TopicDto>> GetTopicsAsync();
    Task<(TopicDto? Topic, string? Error, bool IsConflict)> CreateTopicAsync(CreateTopicRequest req);
    Task<IReadOnlyList<PublisherDto>> GetPublishersAsync();
    Task<(PublisherDto? Publisher, string? Error)> GetOrCreatePublisherAsync(CreatePublisherRequest req);
    Task<IReadOnlyList<BookStatusDto>> GetStatusesAsync();
}

public sealed class BookService(TecNMDbContext db) : IBookService
{
    private const int MinimumStartingFolio = 5001;

    public static string NormalizeSearchText(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return string.Empty;
        }

        var decomposed = value.Trim().Normalize(NormalizationForm.FormD);
        var sb = new StringBuilder(decomposed.Length);
        foreach (var ch in decomposed)
        {
            if (CharUnicodeInfo.GetUnicodeCategory(ch) != UnicodeCategory.NonSpacingMark)
            {
                sb.Append(char.ToLowerInvariant(ch));
            }
        }

        return sb.ToString().Normalize(NormalizationForm.FormC);
    }

    public static string NormalizeFolio(string? rawFolio)
    {
        if (string.IsNullOrWhiteSpace(rawFolio))
        {
            return string.Empty;
        }

        return rawFolio.Trim().TrimStart('#').Trim();
    }

    public async Task<NextFolioDto> GetNextAvailableFolioAsync()
    {
        var existingFolios = await db.Books
            .IgnoreQueryFilters()
            .Select(b => b.Folio)
            .ToListAsync();

        var usedNumbers = new HashSet<int>();
        foreach (var raw in existingFolios)
        {
            var cleaned = NormalizeFolio(raw);
            if (int.TryParse(cleaned, NumberStyles.Integer, CultureInfo.InvariantCulture, out var num)
                && num >= MinimumStartingFolio)
            {
                usedNumbers.Add(num);
            }
        }

        var candidate = usedNumbers.Count > 0
            ? Math.Max(MinimumStartingFolio, usedNumbers.Max() + 1)
            : MinimumStartingFolio;

        while (usedNumbers.Contains(candidate))
        {
            candidate++;
        }

        var folioStr = candidate.ToString(CultureInfo.InvariantCulture);
        return new NextFolioDto(folioStr, candidate);
    }

    public async Task<IReadOnlyList<BookDto>> GetBooksAsync(
        string? search,
        string? field,
        string? status,
        string? sortBy)
    {
        var query = db.Books
            .Include(b => b.Status)
            .Include(b => b.Shelf)
            .Include(b => b.Publisher)
            .Include(b => b.BookTopics)
                .ThenInclude(bt => bt.Topic)
            .AsNoTracking();

        if (!string.IsNullOrWhiteSpace(status) && !status.Equals("all", StringComparison.OrdinalIgnoreCase))
        {
            query = status.ToLowerInvariant() switch
            {
                "disponible" => query.Where(b => b.StatusId == 1),
                "prestado" => query.Where(b => b.StatusId == 2),
                "reparacion" => query.Where(b => b.StatusId == 3),
                "baja" => query.Where(b => b.StatusId == 4),
                "catalogo" => query.Where(b => b.StatusId == 5),
                _ => query
            };
        }

        var books = await query.ToListAsync();

        if (!string.IsNullOrWhiteSpace(search))
        {
            var tokens = search.Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                .Select(NormalizeSearchText)
                .Where(t => !string.IsNullOrEmpty(t))
                .ToArray();

            if (tokens.Length > 0)
            {
                var normalizedField = (field ?? "all").ToLowerInvariant();
                books = books
                    .Where(b => tokens.All(token => BookMatchesToken(b, token, normalizedField)))
                    .ToList();
            }
        }

        books = ApplySorting(books, sortBy);
        return books.Select(MapToDto).ToList();
    }

    public async Task<BookDto?> GetBookByIdAsync(int id)
    {
        var book = await db.Books
            .Include(b => b.Status)
            .Include(b => b.Shelf)
            .Include(b => b.Publisher)
            .Include(b => b.BookTopics)
                .ThenInclude(bt => bt.Topic)
            .AsNoTracking()
            .FirstOrDefaultAsync(b => b.Id == id);

        return book is null ? null : MapToDto(book);
    }

    public async Task<BookMetricsDto> GetMetricsAsync()
    {
        var activeBooks = await db.Books.AsNoTracking().ToListAsync();
        var total = activeBooks.Count;
        var available = activeBooks.Count(b => b.StatusId == 1);
        var borrowed = activeBooks.Count(b => b.StatusId == 2);
        var repair = activeBooks.Count(b => b.StatusId == 3);
        var discard = activeBooks.Count(b => b.StatusId == 4);
        var catalog = activeBooks.Count(b => b.StatusId == 5);

        return new BookMetricsDto(total, available, borrowed, repair, discard, catalog);
    }

    public async Task<(BookDto? Book, string? Error, bool IsConflict)> CreateBookAsync(CreateBookRequest req)
    {
        if (string.IsNullOrWhiteSpace(req.Title))
        {
            return (null, "El título es obligatorio.", false);
        }

        if (string.IsNullOrWhiteSpace(req.Edition))
        {
            return (null, "La edición es obligatoria.", false);
        }

        var (publisher, publisherError) = await ResolvePublisherAsync(req.PublisherId, req.PublisherName);
        if (publisherError is not null || publisher is null)
        {
            return (null, publisherError ?? "La editorial es obligatoria.", false);
        }

        if (string.IsNullOrWhiteSpace(req.Isbn))
        {
            return (null, "El ISBN es obligatorio.", false);
        }

        var normalizedIsbn = req.Isbn.Trim();
        if (normalizedIsbn.Length != 13 || !normalizedIsbn.All(char.IsDigit))
        {
            return (null, "El ISBN debe contener exactamente 13 dígitos.", false);
        }

        if (string.IsNullOrWhiteSpace(req.Dewey))
        {
            return (null, "El código Dewey es obligatorio.", false);
        }

        if (string.IsNullOrWhiteSpace(req.Cutter))
        {
            return (null, "El código Cutter es obligatorio.", false);
        }

        var normalizedDewey = req.Dewey.Trim().ToUpperInvariant();
        var normalizedCutter = req.Cutter.Trim().ToUpperInvariant();
        if (!IsAlphanumeric(normalizedDewey) || normalizedDewey.Length > 10)
        {
            return (null, "El código Dewey solo permite letras y números y máximo 10 caracteres.", false);
        }

        if (!IsAlphanumeric(normalizedCutter) || normalizedCutter.Length > 10)
        {
            return (null, "El código Cutter solo permite letras y números y máximo 10 caracteres.", false);
        }

        if (string.IsNullOrWhiteSpace(req.InitialStatus))
        {
            return (null, "El estado inicial es obligatorio.", false);
        }

        var initialStatus = req.InitialStatus.Trim();
        int resolvedStatusId = initialStatus switch
        {
            "Disponible" => 1,
            "En Catálogo" => 5,
            _ => 0
        };
        if (resolvedStatusId == 0)
        {
            return (null, "El estado inicial solo acepta 'Disponible' o 'En Catálogo'.", false);
        }

        if (req.EstanteNumber < 1)
        {
            return (null, "El estante debe ser un número mayor a 0.", false);
        }
        if (req.ColumnNumber < 1)
        {
            return (null, "La columna debe ser un número mayor a 0.", false);
        }
        if (req.LevelNumber < 1)
        {
            return (null, "El nivel debe ser un número mayor a 0.", false);
        }

        var shelf = await db.Shelves.FirstOrDefaultAsync(s =>
            s.IdStatus
            && s.EstanteNumber == req.EstanteNumber
            && s.ColumnNumber == req.ColumnNumber
            && s.LevelNumber == req.LevelNumber);

        if (shelf is null)
        {
            return (null, "La posición seleccionada no existe en el estante indicado.", false);
        }

        // Un libro puede tener uno o varios temas (relación N:M vía Book_Topic).
        // TopicIds manda si viene; si no, se usa el TopicId único por compatibilidad.
        var requestedTopicIds = (req.TopicIds is { Count: > 0 } ? req.TopicIds : [req.TopicId])
            .Where(id => id > 0)
            .Distinct()
            .ToList();

        if (requestedTopicIds.Count == 0)
        {
            return (null, "El tema es obligatorio.", false);
        }

        var topics = await db.Topics
            .Where(t => requestedTopicIds.Contains(t.Id) && t.IdStatus)
            .ToListAsync();

        if (topics.Count != requestedTopicIds.Count)
        {
            return (null, "Uno de los temas seleccionados no existe.", false);
        }

        // Copias del mismo libro: ISBN, Dewey, Cutter y demás datos pueden repetirse.
        // El único campo único por ejemplar es el folio (resuelto abajo).

        var nextFolio = await GetNextAvailableFolioAsync();
        var requestedFolio = NormalizeFolio(req.Folio);
        string resolvedFolio = nextFolio.NextFolio;

        if (!string.IsNullOrWhiteSpace(requestedFolio))
        {
            var folioAlreadyUsed = await db.Books.IgnoreQueryFilters()
                .AnyAsync(b => b.Folio == requestedFolio);
            if (folioAlreadyUsed)
            {
                resolvedFolio = nextFolio.NextFolio;
            }
            else if (int.TryParse(requestedFolio, NumberStyles.Integer, CultureInfo.InvariantCulture, out var requestedNum)
                     && requestedNum >= MinimumStartingFolio
                     && requestedNum == nextFolio.NumericFolio)
            {
                resolvedFolio = requestedFolio;
            }
            else
            {
                resolvedFolio = nextFolio.NextFolio;
            }
        }

        var authorName = string.IsNullOrWhiteSpace(req.Author) ? "Autor pendiente" : req.Author.Trim();
        var note = string.IsNullOrWhiteSpace(req.Note) ? null : req.Note.Trim();

        var book = new Book
        {
            Title = req.Title.Trim(),
            Note = note,
            Author = authorName,
            Edition = req.Edition.Trim(),
            PublisherId = publisher.Id,
            Folio = resolvedFolio,
            Isbn = normalizedIsbn,
            Dewey = normalizedDewey,
            Cutter = normalizedCutter,
            StatusId = resolvedStatusId,
            ShelfId = shelf.Id,
            DateCreate = DateTime.UtcNow,
            IdStatus = true
        };

        db.Books.Add(book);
        await db.SaveChangesAsync();

        db.BookTopics.AddRange(topics.Select(topic => new BookTopic { BookId = book.Id, TopicId = topic.Id }));
        await db.SaveChangesAsync();

        var created = await db.Books
            .Include(b => b.Status)
            .Include(b => b.Shelf)
            .Include(b => b.Publisher)
            .Include(b => b.BookTopics)
                .ThenInclude(bt => bt.Topic)
            .AsNoTracking()
            .FirstAsync(b => b.Id == book.Id);

        return (MapToDto(created), null, false);
    }
    public async Task<(BookDto? Book, string? Error, bool IsNotFound, bool IsConflict)> UpdateBookAsync(int id, UpdateBookRequest req)
    {
        var book = await db.Books
            .Include(b => b.BookTopics)
            .FirstOrDefaultAsync(b => b.Id == id);

        if (book is null)
        {
            return (null, "Ejemplar no encontrado.", true, false);
        }

        // Un ejemplar ya disponible no regresa a En catálogo (estatus de recién llegados),
        // y uno en baja solo se reactiva a Disponible o En reparación.
        if (book.StatusId == 1 && req.StatusId == 5)
        {
            return (null, "Un ejemplar disponible no puede pasar a En catálogo. Ese estatus es para ejemplares recién llegados.", false, true);
        }

        if (book.StatusId == 4 && req.StatusId == 5)
        {
            return (null, "Un ejemplar en proceso de baja solo puede reactivarse a Disponible o En reparación.", false, true);
        }

        if (string.IsNullOrWhiteSpace(req.Title))
        {
            return (null, "El título es obligatorio.", false, false);
        }

        if (string.IsNullOrWhiteSpace(req.Edition))
        {
            return (null, "La edición es obligatoria.", false, false);
        }

        var (publisher, publisherError) = await ResolvePublisherAsync(req.PublisherId, req.PublisherName);
        if (publisherError is not null || publisher is null)
        {
            return (null, publisherError ?? "La editorial es obligatoria.", false, false);
        }

        if (string.IsNullOrWhiteSpace(req.Dewey))
        {
            return (null, "El código Dewey es obligatorio.", false, false);
        }

        if (string.IsNullOrWhiteSpace(req.Cutter))
        {
            return (null, "El código Cutter es obligatorio.", false, false);
        }

        var normalizedDewey = req.Dewey.Trim().ToUpperInvariant();
        var normalizedCutter = req.Cutter.Trim().ToUpperInvariant();
        if (!IsAlphanumeric(normalizedDewey) || normalizedDewey.Length > 10)
        {
            return (null, "El código Dewey solo permite letras y números y máximo 10 caracteres.", false, false);
        }

        if (!IsAlphanumeric(normalizedCutter) || normalizedCutter.Length > 10)
        {
            return (null, "El código Cutter solo permite letras y números y máximo 10 caracteres.", false, false);
        }

        var requestedFolio = NormalizeFolio(req.Folio);
        string resolvedFolio = book.Folio;
        if (!string.IsNullOrWhiteSpace(requestedFolio))
        {
            var folioAlreadyUsed = await db.Books.IgnoreQueryFilters()
                .AnyAsync(b => b.Id != id && b.Folio == requestedFolio);
            if (!folioAlreadyUsed)
            {
                resolvedFolio = requestedFolio;
            }
        }

        book.Title = req.Title.Trim();
        book.Author = string.IsNullOrWhiteSpace(req.Author) ? "Autor pendiente" : req.Author.Trim();
        book.Edition = req.Edition.Trim();
        book.PublisherId = publisher.Id;
        book.Note = string.IsNullOrWhiteSpace(req.Note) ? null : req.Note.Trim();
        book.Folio = resolvedFolio;
        book.Dewey = normalizedDewey;
        book.Cutter = normalizedCutter;
        book.StatusId = req.StatusId <= 0 ? 1 : req.StatusId;
        book.DateUpdate = DateTime.UtcNow;

        if (!string.IsNullOrWhiteSpace(req.ShelfName))
        {
            var shelf = await ResolveShelfByNameAsync(req.ShelfName);
            if (shelf is null)
            {
                return (null, "La posición de estante no existe.", false, false);
            }
            book.ShelfId = shelf.Id;
        }

        // Copias del mismo libro: Dewey/Cutter repetidos en el mismo estante son válidos.

        await db.SaveChangesAsync();

        if (req.Topics is not null)
        {
            await SyncBookTopicsAsync(book.Id, req.Topics);
        }

        var updated = await db.Books
            .Include(b => b.Status)
            .Include(b => b.Shelf)
            .Include(b => b.Publisher)
            .Include(b => b.BookTopics)
                .ThenInclude(bt => bt.Topic)
            .AsNoTracking()
            .FirstAsync(b => b.Id == id);

        return (MapToDto(updated), null, false, false);
    }

    public async Task<(bool Updated, string? Error, bool IsNotFound, bool IsConflict)> UpdateStatusAsync(int id, UpdateBookStatusRequest req)
    {
        var book = await db.Books.FindAsync(id);
        if (book is null)
        {
            return (false, "Ejemplar no encontrado.", true, false);
        }

        var newStatusId = req.StatusId;
        if (newStatusId < 1 || newStatusId > 5)
        {
            return (false, "Estado inv�lido. Use 1=Disponible, 2=Prestado, 3=Reparaci�n, 4=Baja, 5=En Cat�logo.", false, false);
        }

        if (book.StatusId == newStatusId)
        {
            return (false, "El ejemplar ya tiene ese estado.", false, true);
        }

        if (book.StatusId == 2)
        {
            return (false, "El ejemplar est� prestado. Registra la devoluci�n desde Circulaci�n.", false, true);
        }

        if (newStatusId == 2)
        {
            return (false, "Para prestar un ejemplar usa el módulo de Circulación y Préstamos.", false, true);
        }

        // Un ejemplar ya disponible no regresa a En catálogo (estatus de recién llegados),
        // y uno en baja solo se reactiva a Disponible o En reparación.
        if (book.StatusId == 1 && newStatusId == 5)
        {
            return (false, "Un ejemplar disponible no puede pasar a En catálogo. Ese estatus es para ejemplares recién llegados.", false, true);
        }

        if (book.StatusId == 4 && newStatusId == 5)
        {
            return (false, "Un ejemplar en proceso de baja solo puede reactivarse a Disponible o En reparación.", false, true);
        }

        book.StatusId = newStatusId;
        book.DateUpdate = DateTime.UtcNow;

        if (!string.IsNullOrWhiteSpace(req.Note))
        {
            book.Note = req.Note.Trim();
        }

        await db.SaveChangesAsync();
        return (true, null, false, false);
    }

    public async Task<bool> SoftDeleteAsync(int id)
    {
        var book = await db.Books.FindAsync(id);
        if (book is null)
        {
            return false;
        }

        book.IdStatus = false;
        book.DateDelete = DateTime.UtcNow;

        await db.SaveChangesAsync();
        return true;
    }

    public async Task<IReadOnlyList<ShelfDto>> GetShelvesAsync()
    {
        var shelves = await db.Shelves
            .AsNoTracking()
            .Where(s => s.IdStatus)
            .Select(s => new ShelfDto(s.Id, s.Name, s.EstanteNumber, s.ColumnNumber, s.LevelNumber))
            .ToListAsync();

        return shelves
            .OrderBy(s => s.EstanteNumber)
            .ThenBy(s => s.ColumnNumber)
            .ThenBy(s => s.LevelNumber)
            .ThenBy(s => s.Name)
            .ToList();
    }

    public async Task<IReadOnlyList<ShelfRackDto>> GetShelfRacksAsync()
    {
        var shelves = await db.Shelves.AsNoTracking().Where(s => s.IdStatus).ToListAsync();
        return shelves
            .GroupBy(s => s.EstanteNumber)
            .OrderBy(g => g.Key)
            .Select(g => new ShelfRackDto(
                g.Key,
                g.Max(x => x.ColumnNumber),
                g.Max(x => x.LevelNumber),
                g.Count()))
            .ToList();
    }

    public async Task<(ShelfRackDto? Rack, string? Error, bool IsConflict)> CreateShelfRackAsync(CreateShelfRequest req)
    {
        if (req.RackNumber < 1) return (null, "El número de estante debe ser mayor a 0.", false);
        if (req.Columns < 1) return (null, "Las columnas deben ser mayores a 0.", false);
        if (req.Levels < 1) return (null, "Los niveles deben ser mayores a 0.", false);

        var exists = await db.Shelves.AnyAsync(s => s.IdStatus && s.EstanteNumber == req.RackNumber);
        if (exists)
        {
            return (null, $"El estante {req.RackNumber} ya existe.", true);
        }

        var toAdd = new List<Shelf>();
        for (var c = 1; c <= req.Columns; c++)
        {
            for (var l = 1; l <= req.Levels; l++)
            {
                toAdd.Add(new Shelf
                {
                    Name = $"Estante {req.RackNumber}.{c}.{l}",
                    EstanteNumber = req.RackNumber,
                    ColumnNumber = c,
                    LevelNumber = l,
                    DateCreate = DateTime.UtcNow,
                    IdStatus = true
                });
            }
        }

        db.Shelves.AddRange(toAdd);
        await db.SaveChangesAsync();
        return (new ShelfRackDto(req.RackNumber, req.Columns, req.Levels, toAdd.Count), null, false);
    }

    public async Task<(ShelfRackDto? Rack, string? Error, bool IsNotFound, bool IsConflict)> UpdateShelfRackAsync(int rackNumber, UpdateShelfRequest req)
    {
        if (req.Columns < 1) return (null, "Las columnas deben ser mayores a 0.", false, false);
        if (req.Levels < 1) return (null, "Los niveles deben ser mayores a 0.", false, false);

        var shelves = await db.Shelves.Where(s => s.IdStatus && s.EstanteNumber == rackNumber).ToListAsync();
        if (shelves.Count == 0)
        {
            return (null, "El estante no existe.", true, false);
        }

        var currentCols = shelves.Max(s => s.ColumnNumber);
        var currentLevels = shelves.Max(s => s.LevelNumber);

        var toRemove = shelves
            .Where(s => s.ColumnNumber > req.Columns || s.LevelNumber > req.Levels)
            .ToList();

        if (toRemove.Count > 0)
        {
            var removeIds = toRemove.Select(s => s.Id).ToList();
            var hasBooks = await db.Books.AnyAsync(b => b.IdStatus && removeIds.Contains(b.ShelfId));
            if (hasBooks)
            {
                return (null, "No se puede reducir el estante porque las posiciones a eliminar tienen libros asignados. Mueva los libros primero.", false, true);
            }
            db.Shelves.RemoveRange(toRemove);
        }

        var existing = shelves
            .Where(s => s.ColumnNumber <= req.Columns && s.LevelNumber <= req.Levels)
            .Select(s => (s.ColumnNumber, s.LevelNumber))
            .ToHashSet();

        for (var c = 1; c <= req.Columns; c++)
        {
            for (var l = 1; l <= req.Levels; l++)
            {
                if (existing.Contains((c, l))) continue;
                db.Shelves.Add(new Shelf
                {
                    Name = $"Estante {rackNumber}.{c}.{l}",
                    EstanteNumber = rackNumber,
                    ColumnNumber = c,
                    LevelNumber = l,
                    DateCreate = DateTime.UtcNow,
                    IdStatus = true
                });
            }
        }

        await db.SaveChangesAsync();
        return (new ShelfRackDto(rackNumber, req.Columns, req.Levels, req.Columns * req.Levels), null, false, false);
    }

    public async Task<(bool Deleted, string? Error, bool IsNotFound)> DeleteShelfRackAsync(int rackNumber)
    {
        var shelves = await db.Shelves.Where(s => s.IdStatus && s.EstanteNumber == rackNumber).ToListAsync();
        if (shelves.Count == 0)
        {
            return (false, "El estante no existe.", true);
        }

        var maxRack = await db.Shelves.Where(s => s.IdStatus).MaxAsync(s => (int?)s.EstanteNumber) ?? 0;
        if (rackNumber != maxRack)
        {
            return (false, "Solo se puede eliminar el último estante registrado.", false);
        }

        var shelfIds = shelves.Select(s => s.Id).ToList();
        var hasBooks = await db.Books.AnyAsync(b => b.IdStatus && shelfIds.Contains(b.ShelfId));
        if (hasBooks)
        {
            return (false, "No se puede eliminar el estante porque tiene libros asignados. Mueva los libros primero.", false);
        }

        db.Shelves.RemoveRange(shelves);
        await db.SaveChangesAsync();
        return (true, null, false);
    }

    public async Task<IReadOnlyList<TopicDto>> GetTopicsAsync()
    {
        return await db.Topics
            .AsNoTracking()
            .OrderBy(t => t.Name)
            .Select(t => new TopicDto(t.Id, t.Name))
            .ToListAsync();
    }

    public async Task<(TopicDto? Topic, string? Error, bool IsConflict)> CreateTopicAsync(CreateTopicRequest req)
    {
        if (string.IsNullOrWhiteSpace(req.Name))
        {
            return (null, "El nombre del tema es obligatorio.", false);
        }

        var normalized = NormalizeSearchText(req.Name);
        var existingTopics = await db.Topics.ToListAsync();
        var match = existingTopics.FirstOrDefault(t => NormalizeSearchText(t.Name) == normalized);
        if (match is not null)
        {
            return (null, $"El tema '{match.Name}' ya existe en el catálogo.", true);
        }

        var topic = new Topic
        {
            Name = req.Name.Trim(),
            DateCreate = DateTime.UtcNow,
            IdStatus = true
        };

        db.Topics.Add(topic);
        await db.SaveChangesAsync();
        return (new TopicDto(topic.Id, topic.Name), null, false);
    }

    public async Task<IReadOnlyList<PublisherDto>> GetPublishersAsync()
    {
        return await db.Publishers
            .AsNoTracking()
            .Where(p => p.IdStatus)
            .OrderBy(p => p.Name)
            .Select(p => new PublisherDto(p.Id, p.Name))
            .ToListAsync();
    }

    public async Task<(PublisherDto? Publisher, string? Error)> GetOrCreatePublisherAsync(CreatePublisherRequest req)
    {
        if (string.IsNullOrWhiteSpace(req.Name))
        {
            return (null, "El nombre de la editorial es obligatorio.");
        }

        var (publisher, error) = await ResolvePublisherAsync(0, req.Name);
        if (error is not null || publisher is null)
        {
            return (null, error ?? "El nombre de la editorial es obligatorio.");
        }

        return (new PublisherDto(publisher.Id, publisher.Name), null);
    }

    // La editorial es un catálogo normalizado: por nombre se reutiliza la
    // existente (comparación sin acentos/mayúsculas) o se crea una nueva;
    // por id debe existir en el catálogo.
    private async Task<(Publisher? Publisher, string? Error)> ResolvePublisherAsync(int publisherId, string? publisherName)
    {
        var cleanName = publisherName?.Trim();
        if (!string.IsNullOrWhiteSpace(cleanName))
        {
            var normalized = NormalizeSearchText(cleanName);
            var publishers = await db.Publishers.Where(p => p.IdStatus).ToListAsync();
            var existing = publishers.FirstOrDefault(p => NormalizeSearchText(p.Name) == normalized);
            if (existing is not null)
            {
                return (existing, null);
            }

            var created = new Publisher
            {
                Name = cleanName,
                DateCreate = DateTime.UtcNow,
                IdStatus = true
            };
            db.Publishers.Add(created);
            await db.SaveChangesAsync();
            return (created, null);
        }

        if (publisherId > 0)
        {
            var byId = await db.Publishers.FirstOrDefaultAsync(p => p.Id == publisherId && p.IdStatus);
            return byId is not null
                ? (byId, null)
                : (null, "La editorial seleccionada no existe en el catálogo.");
        }

        return (null, "La editorial es obligatoria.");
    }

    public async Task<IReadOnlyList<BookStatusDto>> GetStatusesAsync()
    {
        return await db.BookStatuses
            .AsNoTracking()
            .OrderBy(s => s.Id)
            .Select(s => new BookStatusDto(s.Id, s.Name))
            .ToListAsync();
    }

    private async Task<Shelf?> ResolveShelfByNameAsync(string rawName)
    {
        var code = CleanShelfCode(rawName);
        var (rack, col, level) = ParseShelfCoordinates(code);
        if (rack == int.MaxValue) return null;
        return await db.Shelves.FirstOrDefaultAsync(s => s.IdStatus && s.EstanteNumber == rack && s.ColumnNumber == col && s.LevelNumber == level);
    }

    private async Task SyncBookTopicsAsync(int bookId, IReadOnlyList<string> rawTopics)
    {
        var cleanedNames = rawTopics
            .SelectMany(t => t.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            .Where(t => !string.IsNullOrWhiteSpace(t))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();

        var existingLinks = await db.BookTopics
            .Where(bt => bt.BookId == bookId)
            .ToListAsync();

        if (existingLinks.Count > 0)
        {
            db.BookTopics.RemoveRange(existingLinks);
            await db.SaveChangesAsync();
        }

        if (cleanedNames.Count == 0)
        {
            return;
        }

        var allTopics = await db.Topics.ToListAsync();
        var normalizedLookup = allTopics.ToDictionary(t => NormalizeSearchText(t.Name), t => t);

        var newLinks = new List<BookTopic>();
        foreach (var name in cleanedNames)
        {
            var key = NormalizeSearchText(name);
            if (!normalizedLookup.TryGetValue(key, out var topic))
            {
                topic = new Topic
                {
                    Name = name.Trim(),
                    DateCreate = DateTime.UtcNow,
                    IdStatus = true
                };
                db.Topics.Add(topic);
                await db.SaveChangesAsync();
                normalizedLookup[key] = topic;
                allTopics.Add(topic);
            }

            newLinks.Add(new BookTopic { BookId = bookId, TopicId = topic.Id });
        }

        db.BookTopics.AddRange(newLinks);
        await db.SaveChangesAsync();
    }
    private static string CleanShelfCode(string rawName)
    {
        var cleaned = rawName.Trim();
        if (cleaned.StartsWith("Estante ", StringComparison.OrdinalIgnoreCase))
        {
            cleaned = cleaned["Estante ".Length..].Trim();
        }
        return cleaned;
    }

    private static (int Rack, int Column, int Level) ParseShelfCoordinates(string rawName)
    {
        var code = CleanShelfCode(rawName);
        var parts = code.Split('.', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        if (parts.Length == 3
            && int.TryParse(parts[0], NumberStyles.Integer, CultureInfo.InvariantCulture, out var r)
            && int.TryParse(parts[1], NumberStyles.Integer, CultureInfo.InvariantCulture, out var c)
            && int.TryParse(parts[2], NumberStyles.Integer, CultureInfo.InvariantCulture, out var l))
        {
            return (r, c, l);
        }
        return (int.MaxValue, int.MaxValue, int.MaxValue);
    }

    private static bool BookMatchesToken(Book book, string token, string field)
    {
        static bool Contains(string? source, string t) =>
            !string.IsNullOrEmpty(source) && NormalizeSearchText(source).Contains(t);

        var shelfName = book.Shelf?.Name;
        var shelfCode = shelfName?.Replace("Estante ", "", StringComparison.OrdinalIgnoreCase);
        var topicNames = book.BookTopics?.Select(bt => bt.Topic?.Name).Where(n => !string.IsNullOrWhiteSpace(n)).ToList() ?? [];
        var author = book.Author;
        var statusName = book.Status?.Name;
        var publisherName = book.Publisher?.Name;
        var edition = book.Edition;

        return field switch
        {
            "titulo" => Contains(book.Title, token),
            "autor" => Contains(author, token),
            "editorial" or "publisher" => Contains(publisherName, token),
            "edicion" or "edition" => Contains(edition, token),
            "dewey" => Contains(book.Dewey, token),
            "cutter" => Contains(book.Cutter, token),
            "folio" => Contains(book.Folio, token),
            "estante" => Contains(shelfName, token) || Contains(shelfCode, token),
            "tema" => topicNames.Any(t => Contains(t, token)),
            _ => Contains(book.Title, token)
                 || Contains(author, token)
                 || Contains(publisherName, token)
                 || Contains(edition, token)
                 || Contains(book.Dewey, token)
                 || Contains(book.Cutter, token)
                 || Contains(book.Folio, token)
                 || Contains(shelfName, token)
                 || Contains(shelfCode, token)
                 || Contains(statusName, token)
                 || topicNames.Any(t => Contains(t, token))
        };
    }

    private static List<Book> ApplySorting(List<Book> books, string? sortBy)
    {
        return (sortBy ?? "dewey").ToLowerInvariant() switch
        {
            "titulo" => books.OrderBy(b => b.Title).ThenBy(b => b.Dewey).ToList(),
            "autor" => books.OrderBy(b => b.Author).ThenBy(b => b.Title).ToList(),
            "recientes" => books.OrderByDescending(b => b.DateCreate).ThenByDescending(b => b.Id).ToList(),
            _ => books.OrderBy(b => b.Dewey).ThenBy(b => b.Cutter).ThenBy(b => b.Title).ToList()
        };
    }

    private static BookDto MapToDto(Book book)
    {
        var topics = book.BookTopics?
            .Select(bt => bt.Topic?.Name ?? "")
            .Where(n => !string.IsNullOrWhiteSpace(n))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(n => n)
            .ToList() ?? [];

        return new BookDto(
            book.Id,
            book.Title,
            book.Note,
            book.Author,
            book.Edition,
            book.PublisherId,
            book.Publisher?.Name,
            book.Folio,
            book.Dewey,
            book.Cutter,
            book.StatusId,
            book.Status?.Name ?? "Desconocido",
            book.ShelfId,
            book.Shelf?.Name ?? "General",
            book.StatusId == 1 ? "1/1" : "0/1",
            book.StatusId == 1 ? 100 : 0,
            topics,
            book.Isbn
        );
    }

    private static bool IsAlphanumeric(string value)
    {
        foreach (var ch in value)
        {
            if (!char.IsLetterOrDigit(ch))
            {
                return false;
            }
        }

        return true;
    }
}
