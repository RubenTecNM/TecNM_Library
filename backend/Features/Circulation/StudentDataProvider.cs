using TecNM.Api.Features.Books;

namespace TecNM.Api.Features.Circulation;

public interface IStudentDataProvider
{
    Task<StudentDataDto?> GetByMatriculaAsync(string matricula);
    Task<StudentDataDto?> SearchAsync(string query);
}

public sealed class MockStudentDataProvider : IStudentDataProvider
{
    private static readonly Dictionary<string, StudentDataDto> Seed = new(StringComparer.OrdinalIgnoreCase)
    {
        // Alumnos
        ["21050001"] = new("21050001", "Carlos Eduardo Hernández López", "Ing. Informática", "8º", "Alumno", "21050001@monclova.tecnm.mx", "Matutino", 0),
        ["21050002"] = new("21050002", "Sofía Guadalupe Martínez Garza", "Ing. Industrial", "6º", "Alumno", "21050002@monclova.tecnm.mx", "Matutino", 0),
        ["22050015"] = new("22050015", "Diego Alejandro Ramírez Flores", "Ing. Mecatrónica", "4º", "Alumno", "22050015@monclova.tecnm.mx", "Vespertino", 0),
        ["23050040"] = new("23050040", "Valeria Fernanda Castillo Morales", "Ing. en Gestión Empresarial", "2º", "Alumno", "23050040@monclova.tecnm.mx", "Matutino", 0),
        ["21050319"] = new("21050319", "Carlos Eduardo González Mendoza", "Ing. Informática", "7º", "Alumno", "carlos.mendoza@monclova.tecnm.mx", "Matutino", 0),
        ["20051280"] = new("20051280", "Lucía Fernanda Castillo Ríos", "Ing. en Gestión Empresarial", "9º", "Alumno", "lucia.castillo@monclova.tecnm.mx", "Vespertino", 0),

        // Docentes
        ["DOC-ISC-014"] = new("DOC-ISC-014", "Ing. Roberto Carlos Garza Villarreal", "Ing. Informática", null, "Docente", "roberto.garza@monclova.tecnm.mx", "Matutino", 0),
        ["DOC-IND-008"] = new("DOC-IND-008", "M.C. Patricia Elena Morales Ruiz", "Ing. Industrial", null, "Docente", "patricia.morales@monclova.tecnm.mx", "Vespertino", 0),
        ["EMP-0412"] = new("EMP-0412", "Dr. Fernando Garza Ríos", "Ing. Mecatrónica", null, "Docente", "fernando.garza@monclova.tecnm.mx", "Matutino", 0),

        // Directivos
        ["ADM-DIR-001"] = new("ADM-DIR-001", "Ing. Raúl Alejandro Morales Castro", "Dirección General", null, "Directivo", "direccion@monclova.tecnm.mx", "Matutino", 0),

        // Administrativos
        ["ADM-ESC-003"] = new("ADM-ESC-003", "Lic. Laura Beatriz Sánchez Ortiz", "Servicios Escolares", null, "Administrativo", "laura.sanchez@monclova.tecnm.mx", "Matutino", 0),
        ["ADM-REC-007"] = new("ADM-REC-007", "C.P. Jorge Luis Treviño Mendoza", "Recursos Financieros", null, "Administrativo", "jorge.trevino@monclova.tecnm.mx", "Matutino", 0),

        // Intendencia
        ["INT-MNT-005"] = new("INT-MNT-005", "Juan Manuel Rodríguez Pérez", "Mantenimiento e Intendencia", null, "Intendencia", "juan.rodriguez@monclova.tecnm.mx", "Matutino", 0),
    };

    public Task<StudentDataDto?> GetByMatriculaAsync(string matricula)
    {
        return SearchAsync(matricula);
    }

    public Task<StudentDataDto?> SearchAsync(string query)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return Task.FromResult<StudentDataDto?>(null);
        }

        var clean = query.Trim();
        var normalizedQuery = BookService.NormalizeSearchText(clean);

        // 1. Coincidencia exacta por matrícula o número de empleado
        if (Seed.TryGetValue(clean, out var exactById))
        {
            return Task.FromResult<StudentDataDto?>(exactById);
        }

        // 2. Coincidencia exacta por correo institucional
        var exactByEmail = Seed.Values.FirstOrDefault(item =>
            string.Equals(item.Correo, clean, StringComparison.OrdinalIgnoreCase));
        if (exactByEmail is not null)
        {
            return Task.FromResult<StudentDataDto?>(exactByEmail);
        }

        // 3. Búsqueda parcial por matrícula, correo, nombre o apellidos
        var tokens = normalizedQuery.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        var partialMatch = Seed.Values.FirstOrDefault(item =>
        {
            if (item.Matricula.Contains(clean, StringComparison.OrdinalIgnoreCase)
                || item.Correo.Contains(clean, StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }

            var normalizedName = BookService.NormalizeSearchText(item.Nombre);
            if (normalizedName.Contains(normalizedQuery, StringComparison.Ordinal))
            {
                return true;
            }

            return tokens.Length > 1 && tokens.All(token => normalizedName.Contains(token, StringComparison.Ordinal));
        });

        return Task.FromResult(partialMatch);
    }
}
