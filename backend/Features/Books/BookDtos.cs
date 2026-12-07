using System.ComponentModel.DataAnnotations;

namespace TecNM.Api.Features.Books;

public record BookDto(
    int Id,
    string Title,
    string? Note,
    string? Author,
    string Folio,
    string Dewey,
    string Cutter,
    int StatusId,
    string StatusName,
    int ShelfId,
    string ShelfName,
    string AvailableText,
    int AvailabilityPercent,
    IReadOnlyList<string> Topics,
    string? Isbn = null
);

public record BookMetricsDto(
    int TotalBooks,
    int AvailableCount,
    int BorrowedCount,
    int RepairCount,
    int DiscardCount,
    int CatalogCount
);

public record NextFolioDto(
    string NextFolio,
    int NumericFolio
);

public record BookSearchQuery(
    string? Search = null,
    string? Field = "all",
    string? Status = "all",
    string? SortBy = "dewey"
);

public record CreateBookRequest(
    [property: Required(ErrorMessage = "El título es obligatorio.")]
    string Title,
    string? Author,
    string? Note,
    string? Folio,
    [property: Required(ErrorMessage = "El ISBN es obligatorio.")]
    [property: RegularExpression(@"^\d{13}$", ErrorMessage = "El ISBN debe contener exactamente 13 dígitos.")]
    string Isbn,
    [property: Required(ErrorMessage = "El código Dewey es obligatorio.")]
    [property: MaxLength(10, ErrorMessage = "El código Dewey no puede exceder 10 caracteres.")]
    [property: RegularExpression(@"^[A-Za-z0-9]+$", ErrorMessage = "El código Dewey solo permite letras y números.")]
    string Dewey,
    [property: Required(ErrorMessage = "El código Cutter es obligatorio.")]
    [property: MaxLength(10, ErrorMessage = "El código Cutter no puede exceder 10 caracteres.")]
    [property: RegularExpression(@"^[A-Za-z0-9]+$", ErrorMessage = "El código Cutter solo permite letras y números.")]
    string Cutter,
    [property: Required(ErrorMessage = "El estado inicial es obligatorio.")]
    [property: RegularExpression(@"^(Disponible|En Catálogo)$", ErrorMessage = "El estado inicial solo acepta 'Disponible' o 'En Catálogo'.")]
    string InitialStatus,
    [property: Range(1, int.MaxValue, ErrorMessage = "EstanteNumber debe ser mayor a 0.")]
    int EstanteNumber,
    [property: Range(1, int.MaxValue, ErrorMessage = "ColumnNumber debe ser mayor a 0.")]
    int ColumnNumber,
    [property: Range(1, int.MaxValue, ErrorMessage = "LevelNumber debe ser mayor a 0.")]
    int LevelNumber,
    [property: Range(1, int.MaxValue, ErrorMessage = "TopicId debe ser mayor a 0.")]
    int TopicId,
    int StatusId = 0,
    int ShelfId = 0,
    string? ShelfName = null,
    IReadOnlyList<string>? Topics = null
);

public record UpdateBookRequest(
    string Title,
    string? Author,
    string? Note,
    string? Folio,
    string Dewey,
    string Cutter,
    int StatusId,
    string? ShelfName = null,
    IReadOnlyList<string>? Topics = null
);

public record UpdateBookStatusRequest(
    int StatusId,
    string? Note
);

public record CreateShelfRequest(string Name);
public record CreateTopicRequest(string Name);

public record ShelfDto(
    int Id,
    string Name,
    int EstanteNumber = 0,
    int ColumnNumber = 0,
    int LevelNumber = 0
);
public record TopicDto(int Id, string Name);
public record BookStatusDto(int Id, string Name);
