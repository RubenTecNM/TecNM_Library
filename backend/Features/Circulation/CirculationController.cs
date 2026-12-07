using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Circulation;

[ApiController]
[Route("api/[controller]")]
public sealed class CirculationController(
    ICirculationService circulationService,
    IStudentDataProvider studentDataProvider) : ControllerBase
{
    [HttpGet("students/{matricula}")]
    [Authorize]
    public async Task<ActionResult<StudentDataDto>> GetStudentByMatricula(string matricula)
    {
        var student = await studentDataProvider.GetByMatriculaAsync(matricula);
        if (student is null)
        {
            return NotFound(new { message = "Matrícula no encontrada." });
        }

        return Ok(student);
    }

    [HttpGet("loans")]
    [Authorize]
    public async Task<ActionResult> GetCirculationSummary(
        [FromQuery] string? tipoUsuario = null,
        [FromQuery] string? carrera = null,
        [FromQuery] string? search = null)
    {
        if (!string.IsNullOrWhiteSpace(search))
        {
            var activeLoans = await circulationService.SearchActiveLoansAsync(search, tipoUsuario, carrera);
            return Ok(activeLoans);
        }

        var summary = await circulationService.GetCirculationSummaryAsync(tipoUsuario, carrera);
        return Ok(summary);
    }

    [HttpPost("loans")]
    [Authorize(Roles = "Admin,Librarian")]
    public async Task<ActionResult<CirculationLoanDto>> CreateLoan([FromBody] CreateLoanRequest req)
    {
        var (loan, error, isConflict) = await circulationService.CreateLoanAsync(req);
        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        return Ok(loan);
    }

    [HttpPut("loans/{id:int}/return")]
    [Authorize(Roles = "Admin,Librarian")]
    public async Task<ActionResult<CirculationLoanDto>> ReturnLoan(
        int id,
        [FromBody] ReturnLoanRequest? req = null,
        [FromQuery] bool? isDamaged = null)
    {
        var damaged = isDamaged ?? req?.IsDamaged ?? false;
        var (loan, error, isNotFound) = await circulationService.ReturnLoanAsync(id, damaged);
        if (isNotFound)
        {
            return NotFound(new { message = error });
        }

        if (error is not null)
        {
            return BadRequest(new { message = error });
        }

        return Ok(loan);
    }

    [HttpPut("loans/{id:int}/renew")]
    [Authorize(Roles = "Admin,Librarian")]
    public async Task<ActionResult<CirculationLoanDto>> RenewLoan(int id)
    {
        var (loan, error, isNotFound) = await circulationService.RenewLoanAsync(id);
        if (isNotFound)
        {
            return NotFound(new { message = error });
        }

        if (error is not null)
        {
            return BadRequest(new { message = error });
        }

        return Ok(loan);
    }
}
