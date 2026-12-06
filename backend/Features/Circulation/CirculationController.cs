using Microsoft.AspNetCore.Mvc;

namespace TecNM.Api.Features.Circulation;

[ApiController]
[Route("api/[controller]")]
public sealed class CirculationController(
    ICirculationService circulationService,
    IStudentDataProvider studentDataProvider) : ControllerBase
{
    [HttpGet("students/{matricula}")]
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
    public async Task<ActionResult<CirculationSummaryDto>> GetCirculationSummary(
        [FromQuery] string? tipoUsuario = null,
        [FromQuery] string? carrera = null)
    {
        var summary = await circulationService.GetCirculationSummaryAsync(tipoUsuario, carrera);
        return Ok(summary);
    }

    [HttpPost("loans")]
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
    public async Task<ActionResult<CirculationLoanDto>> ReturnLoan(int id)
    {
        var (loan, error, isNotFound) = await circulationService.ReturnLoanAsync(id);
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
