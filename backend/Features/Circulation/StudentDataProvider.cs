using System.Globalization;
using System.Text;

namespace TecNM.Api.Features.Circulation;

public interface IStudentDataProvider
{
    Task<StudentDataDto?> GetByMatriculaAsync(string matricula);
    Task<StudentDataDto?> SearchAsync(string query);
}

public sealed class MockStudentDataProvider : IStudentDataProvider
{
    private static readonly StudentDataDto[] Directory =
    [
        new("21050001", "Carlos Eduardo Hernández López", "Ing. Informática", "8", "Alumno", "21050001@monclova.tecnm.mx", "Matutino"),
        new("21050319", "González Mendoza, Carlos Eduardo", "Ing. Informática", "7", "Alumno", "carlos.mendoza@monclova.tecnm.mx", "Matutino"),
        new("20051280", "Castillo R., Lucía Fernanda", "Ing. en Gestión Empresarial", "9", "Alumno", "lucia.castillo@monclova.tecnm.mx", "Vespertino"),
        new("21050002", "Sofía Guadalupe Martínez Garza", "Ing. Industrial", "6", "Alumno", "21050002@monclova.tecnm.mx", "Matutino"),
        new("22050015", "Diego Alejandro Ramírez Flores", "Ing. Mecatrónica", "4", "Alumno", "22050015@monclova.tecnm.mx", "Vespertino"),
        new("23050040", "Valeria Fernanda Castillo Morales", "Ing. en Gestión Empresarial", "2", "Alumno", "23050040@monclova.tecnm.mx", "Matutino"),
        new("DOC-ISC-014", "Ing. Roberto Carlos Garza Villarreal", "Ing. Informática", null, "Docente", "roberto.garza@monclova.tecnm.mx", "Matutino"),
        new("DOC-IND-008", "M.C. Patricia Elena Morales Ruiz", "Ing. Industrial", null, "Docente", "patricia.morales@monclova.tecnm.mx", "Vespertino"),
        new("EMP-0412", "Dr. Fernando Garza Ríos", "Ing. Mecatrónica", null, "Docente", "fernando.garza@monclova.tecnm.mx", "Matutino"),
        new("ADM-DIR-001", "M.A. Raúl Armando Mendoza Trevino", "Dirección General", null, "Directivo", "direccion@monclova.tecnm.mx", "Matutino"),
        new("ADM-BIB-003", "Lic. Martha Elena Vázquez Torres", "Administración / Biblioteca", null, "Administrativo", "martha.vazquez@monclova.tecnm.mx", "Matutino"),
        new("INT-MNT-005", "Sr. José Luis Hernández Pérez", "Personal de Intendencia", null, "Intendencia", "jose.hernandez@monclova.tecnm.mx", "Matutino"),
    ];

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

    private static string Normalize(string? value)
    {
        if (string.IsNullOrWhiteSpace(value)) return string.Empty;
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

    public Task<StudentDataDto?> GetByMatriculaAsync(string matricula) => SearchAsync(matricula);

    public Task<StudentDataDto?> SearchAsync(string query)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return Task.FromResult<StudentDataDto?>(null);
        }

        var clean = query.Trim();
        var normQuery = Normalize(clean);

        var exact = Directory.FirstOrDefault(item =>
            item.Matricula.Equals(clean, StringComparison.OrdinalIgnoreCase)
            || item.Correo.Equals(clean, StringComparison.OrdinalIgnoreCase));

        if (exact is not null)
        {
            return Task.FromResult<StudentDataDto?>(exact);
        }

        var partial = Directory.FirstOrDefault(item =>
            Normalize(item.Nombre).Contains(normQuery, StringComparison.Ordinal)
            || Normalize(item.Correo).Contains(normQuery, StringComparison.Ordinal)
            || Normalize(item.Matricula).Contains(normQuery, StringComparison.Ordinal)
            || Normalize(item.Tipo).Contains(normQuery, StringComparison.Ordinal));

        if (partial is not null)
        {
            return Task.FromResult<StudentDataDto?>(partial);
        }

        // Fallback determinístico si ingresan una matrícula o número de empleado nuevo
        var upper = clean.ToUpperInvariant();
        var isStaff = upper.StartsWith("DOC", StringComparison.Ordinal)
            || upper.StartsWith("EMP", StringComparison.Ordinal)
            || upper.StartsWith("ADM", StringComparison.Ordinal)
            || upper.StartsWith("DIR", StringComparison.Ordinal)
            || upper.StartsWith("INT", StringComparison.Ordinal);

        if (!isStaff && !char.IsDigit(upper[0]))
        {
            return Task.FromResult<StudentDataDto?>(null);
        }

        var tipo = upper switch
        {
            _ when upper.StartsWith("DIR", StringComparison.Ordinal) => "Directivo",
            _ when upper.StartsWith("ADM", StringComparison.Ordinal) => "Administrativo",
            _ when upper.StartsWith("INT", StringComparison.Ordinal) => "Intendencia",
            _ when isStaff => "Docente",
            _ => "Alumno"
        };

        var hash = Math.Abs(StringComparer.OrdinalIgnoreCase.GetHashCode(upper));
        var career = isStaff ? "Personal Institucional" : MockCareers[hash % MockCareers.Length];
        var semester = isStaff ? "N/A" : ((hash % 9) + 1).ToString(CultureInfo.InvariantCulture);
        var email = $"{upper.ToLowerInvariant().Replace(" ", "")}@monclova.tecnm.mx";
        var nombre = isStaff ? $"Personal Institucional ({upper})" : $"Alumno Simulado ({upper})";

        return Task.FromResult<StudentDataDto?>(new StudentDataDto(
            Matricula: upper,
            Nombre: nombre,
            Carrera: career,
            Semestre: semester,
            Tipo: tipo,
            Correo: email,
            Turno: "Matutino",
            PrestamosActivos: 0
        ));
    }
}
