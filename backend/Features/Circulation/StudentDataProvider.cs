namespace TecNM.Api.Features.Circulation;

public interface IStudentDataProvider
{
    Task<StudentDataDto?> GetByMatriculaAsync(string matricula);
}

public sealed class MockStudentDataProvider : IStudentDataProvider
{
    private static readonly Dictionary<string, StudentDataDto> Seed = new(StringComparer.OrdinalIgnoreCase)
    {
        ["21050001"] = new("21050001", "Carlos Eduardo Hernández López", "Ing. Informática", "8", "Alumno"),
        ["21050002"] = new("21050002", "Sofía Guadalupe Martínez Garza", "Ing. Industrial", "6", "Alumno"),
        ["22050015"] = new("22050015", "Diego Alejandro Ramírez Flores", "Ing. Mecatrónica", "4", "Alumno"),
        ["23050040"] = new("23050040", "Valeria Fernanda Castillo Morales", "Ing. en Gestión Empresarial", "2", "Alumno"),
        ["DOC-ISC-014"] = new("DOC-ISC-014", "Ing. Roberto Carlos Garza Villarreal", "Ing. Informática", null, "Docente"),
        ["DOC-IND-008"] = new("DOC-IND-008", "M.C. Patricia Elena Morales Ruiz", "Ing. Industrial", null, "Docente"),
    };

    private static readonly string[] MockCareers =
    [
        "Ing. Informática",
        "Ing. Industrial",
        "Ing. Mecatrónica",
        "Ing. Mecánica",
        "Ing. en Gestión Empresarial",
        "Ing. en Energías Renovables",
        "Ing. Electrónica",
    ];

    public Task<StudentDataDto?> GetByMatriculaAsync(string matricula)
    {
        if (string.IsNullOrWhiteSpace(matricula))
        {
            return Task.FromResult<StudentDataDto?>(null);
        }

        var normalized = matricula.Trim().ToUpperInvariant();
        if (Seed.TryGetValue(normalized, out var found))
        {
            return Task.FromResult<StudentDataDto?>(found);
        }

        var isDocente = normalized.StartsWith("DOC", StringComparison.OrdinalIgnoreCase)
            || normalized.StartsWith("EMP", StringComparison.OrdinalIgnoreCase)
            || !char.IsDigit(normalized[0]);

        var hash = Math.Abs(StringComparer.OrdinalIgnoreCase.GetHashCode(normalized));
        var career = MockCareers[hash % MockCareers.Length];
        var semester = isDocente ? null : ((hash % 9) + 1).ToString();
        var tipo = isDocente ? "Docente" : "Alumno";
        var nombre = isDocente ? $"Docente Simulado ({normalized})" : $"Alumno Simulado ({normalized})";

        return Task.FromResult<StudentDataDto?>(new StudentDataDto(
            Matricula: normalized,
            Nombre: nombre,
            Carrera: career,
            Semestre: semester,
            Tipo: tipo
        ));
    }
}
