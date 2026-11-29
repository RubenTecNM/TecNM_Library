namespace TecNM.Api.Features.Books;

public class Visit
{
    public int Id { get; set; }
    public string VisitorName { get; set; } = string.Empty;
    public string VisitorType { get; set; } = "Alumno";
    public string Gender { get; set; } = string.Empty;
    public int? MajorId { get; set; }
    public int LibrarianId { get; set; }
    public int ServiceId { get; set; }
    public DateTime EntryDate { get; set; } = DateTime.UtcNow;
    public string Shift { get; set; } = "Matutino";
    public string? Notes { get; set; }

    public int IdUserCreate { get; set; } = 1;
    public DateTime DateCreate { get; set; } = DateTime.UtcNow;
    public int? IdUserUpdate { get; set; }
    public DateTime? DateUpdate { get; set; }
    public int? IdUserDelete { get; set; }
    public DateTime? DateDelete { get; set; }
    public bool IdStatus { get; set; } = true;

    public Major? Major { get; set; }
    public Borrower? Librarian { get; set; }
    public Service? Service { get; set; }
}
