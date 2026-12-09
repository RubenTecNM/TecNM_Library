namespace TecNM.Api.Features.Books;

/// <summary>
/// Mapea un correo institucional de LoginControl a un rol del módulo de biblioteca.
/// Los correos no presentes se consideran rol Lector.
/// </summary>
public class UserAccess
{
    public int Id { get; set; }
    public string Email { get; set; } = string.Empty;
    public int RoleId { get; set; } = 3;

    public int IdUserCreate { get; set; } = 1;
    public DateTime DateCreate { get; set; } = DateTime.UtcNow;
    public int? IdUserUpdate { get; set; }
    public DateTime? DateUpdate { get; set; }
    public int? IdUserDelete { get; set; }
    public DateTime? DateDelete { get; set; }
    public bool IdStatus { get; set; } = true;

    public Role? Role { get; set; }
}
