using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using TecNM.Api.Core.Realtime;

namespace TecNM.Api.Features.Circulation;

[ApiController]
[Authorize(Roles = "Bibliotecario")]
[Route("api/[controller]")]
public sealed class CirculationController(
    ICirculationService circulationService,
    IHubContext<LibraryHub> hubContext) : ControllerBase
{
    private async Task NotifyCirculationAsync(string message, int? loanId = null)
    {
        await hubContext.Clients.All.SendAsync("circulationUpdated", new { message, loanId });
    }
    [HttpGet("students")]
    public async Task<ActionResult<StudentDataDto>> SearchBorrower([FromQuery] string query)
    {
        if (string.IsNullOrWhiteSpace(query))
        {
            return BadRequest(new { message = "Debe proporcionar un término de búsqueda." });
        }

        var borrower = await circulationService.LookupBorrowerAsync(query);
        if (borrower is null)
        {
            return NotFound(new { message = "Prestatario no encontrado." });
        }

        return Ok(borrower);
    }

    [HttpGet("students/{matricula}")]
    public async Task<ActionResult<StudentDataDto>> GetStudentByMatricula(string matricula)
    {
        var student = await circulationService.LookupBorrowerAsync(matricula);
        if (student is null)
        {
            return NotFound(new { message = "Matrícula no encontrada." });
        }

        return Ok(student);
    }

    [HttpGet("loans")]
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
    public async Task<ActionResult<CirculationLoanDto>> CreateLoan([FromBody] CreateLoanRequest req)
    {
        var (loan, error, isConflict) = await circulationService.CreateLoanAsync(req);
        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        await NotifyCirculationAsync($"Se registró un nuevo préstamo (folio {loan!.LoanFolio}).", loan.Id);
        return Ok(loan);
    }

    [HttpPut("loans/{id:int}/return")]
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

        await NotifyCirculationAsync($"Se registró la devolución del préstamo {id}.", id);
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

        await NotifyCirculationAsync($"Se renovó el préstamo {id}.", id);
        return Ok(loan);
    }
}
