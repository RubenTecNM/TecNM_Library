using System.ComponentModel.DataAnnotations;

namespace TecNM.Api.Features.Books;

public record BookDto(
    int Id,
    string Title,
    string? Note,
    string? Author,
    string? Edition,
    int PublisherId,
    string? PublisherName,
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
    [Required(ErrorMessage = "El título es obligatorio.")]
    string Title,
    string? Author,
    string? Note,
    [Required(ErrorMessage = "La edición es obligatoria.")]
    [MaxLength(100, ErrorMessage = "La edición no puede exceder 100 caracteres.")]
    string Edition,
    string? Folio,
    [Required(ErrorMessage = "El ISBN es obligatorio.")]
    [RegularExpression(@"^\d{13}$", ErrorMessage = "El ISBN debe contener exactamente 13 dígitos.")]
    string Isbn,
    [Required(ErrorMessage = "El código Dewey es obligatorio.")]
    [MaxLength(10, ErrorMessage = "El código Dewey no puede exceder 10 caracteres.")]
    [RegularExpression(@"^[A-Za-z0-9]+$", ErrorMessage = "El código Dewey solo permite letras y números.")]
    string Dewey,
    [Required(ErrorMessage = "El código Cutter es obligatorio.")]
    [MaxLength(10, ErrorMessage = "El código Cutter no puede exceder 10 caracteres.")]
    [RegularExpression(@"^[A-Za-z0-9]+$", ErrorMessage = "El código Cutter solo permite letras y números.")]
    string Cutter,
    [Required(ErrorMessage = "El estado inicial es obligatorio.")]
    [RegularExpression(@"^(Disponible|En Catálogo)$", ErrorMessage = "El estado inicial solo acepta 'Disponible' o 'En Catálogo'.")]
    string InitialStatus,
    [Range(1, int.MaxValue, ErrorMessage = "EstanteNumber debe ser mayor a 0.")]
    int EstanteNumber,
    [Range(1, int.MaxValue, ErrorMessage = "ColumnNumber debe ser mayor a 0.")]
    int ColumnNumber,
    [Range(1, int.MaxValue, ErrorMessage = "LevelNumber debe ser mayor a 0.")]
    int LevelNumber,
    [Range(1, int.MaxValue, ErrorMessage = "TopicId debe ser mayor a 0.")]
    int TopicId,
    int StatusId = 0,
    int ShelfId = 0,
    string? ShelfName = null,
    IReadOnlyList<string>? Topics = null,
    IReadOnlyList<int>? TopicIds = null,
    int PublisherId = 0,
    [MaxLength(100, ErrorMessage = "La editorial no puede exceder 100 caracteres.")]
    string? PublisherName = null
);

public record UpdateBookRequest(
    string Title,
    string? Author,
    string? Note,
    string? Edition,
    string? Folio,
    string Dewey,
    string Cutter,
    int StatusId,
    string? ShelfName = null,
    IReadOnlyList<string>? Topics = null,
    int PublisherId = 0,
    string? PublisherName = null
);

public record UpdateBookStatusRequest(
    int StatusId,
    string? Note
);

public record CreateShelfRequest(int RackNumber, int Columns, int Levels);
public record UpdateShelfRequest(int Columns, int Levels);
public record CreateTopicRequest(string Name);

public record ShelfDto(
    int Id,
    string Name,
    int EstanteNumber = 0,
    int ColumnNumber = 0,
    int LevelNumber = 0
);
public record ShelfRackDto(
    int RackNumber,
    int Columns,
    int Levels,
    int Positions
);
public record TopicDto(int Id, string Name);
public record BookStatusDto(int Id, string Name);
public record PublisherDto(int Id, string Name);
public record CreatePublisherRequest(
    [Required(ErrorMessage = "El nombre de la editorial es obligatorio.")]
    [MaxLength(100, ErrorMessage = "La editorial no puede exceder 100 caracteres.")]
    string Name);
