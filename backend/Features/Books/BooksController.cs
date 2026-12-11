using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.SignalR;
using TecNM.Api.Core.Realtime;

namespace TecNM.Api.Features.Books;

[ApiController]
[Route("api/[controller]")]
public sealed class BooksController(IBookService bookService, IHubContext<LibraryHub> hubContext) : ControllerBase
{
    private async Task NotifyInventoryAsync(string message, int? bookId = null)
    {
        await hubContext.Clients.All.SendAsync("inventoryUpdated", new { message, bookId });
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet]
    public async Task<ActionResult<IEnumerable<BookDto>>> GetBooks(
        [FromQuery] string? search = null,
        [FromQuery] string? field = "all",
        [FromQuery] string? status = "all",
        [FromQuery] string? sortBy = "dewey")
    {
        var books = await bookService.GetBooksAsync(search, field, status, sortBy);
        return Ok(books);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpGet("next-folio")]
    public async Task<ActionResult<NextFolioDto>> GetNextFolio()
    {
        var dto = await bookService.GetNextAvailableFolioAsync();
        return Ok(dto);
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("{id:int}")]
    public async Task<ActionResult<BookDto>> GetBook(int id)
    {
        var dto = await bookService.GetBookByIdAsync(id);
        if (dto is null)
        {
            return NotFound(new { message = "Ejemplar no encontrado." });
        }

        return Ok(dto);
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("metrics")]
    public async Task<ActionResult<BookMetricsDto>> GetMetrics()
    {
        var metrics = await bookService.GetMetricsAsync();
        return Ok(metrics);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPost]
    public async Task<ActionResult<BookDto>> CreateBook([FromBody] CreateBookRequest req)
    {
        var (book, error, isConflict) = await bookService.CreateBookAsync(req);
        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        await NotifyInventoryAsync($"Se agregó el ejemplar (folio {book!.Folio}).", book.Id);
        return CreatedAtAction(nameof(GetBook), new { id = book.Id }, book);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPut("{id:int}")]
    public async Task<ActionResult<BookDto>> UpdateBook(int id, [FromBody] UpdateBookRequest req)
    {
        var (book, error, isNotFound, isConflict) = await bookService.UpdateBookAsync(id, req);
        if (isNotFound)
        {
            return NotFound(new { message = error });
        }

        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        await NotifyInventoryAsync($"Se actualizó el ejemplar (folio {book!.Folio}).", book.Id);
        return Ok(book);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPut("{id:int}/status")]
    public async Task<IActionResult> UpdateStatus(int id, [FromBody] UpdateBookStatusRequest req)
    {
        var (updated, error, isNotFound, isConflict) = await bookService.UpdateStatusAsync(id, req);
        if (isNotFound)
        {
            return NotFound(new { message = error ?? "Ejemplar no encontrado." });
        }

        if (error is not null || !updated)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        await NotifyInventoryAsync($"Se actualizó el estado del ejemplar {id} (nuevo estado: {req.StatusId}).", id);
        return Ok(new { message = "Estado actualizado correctamente.", bookId = id, statusId = req.StatusId });
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpDelete("{id:int}")]
    public async Task<IActionResult> SoftDelete(int id)
    {
        var deleted = await bookService.SoftDeleteAsync(id);
        if (!deleted)
        {
            return NotFound(new { message = "Ejemplar no encontrado." });
        }

        await NotifyInventoryAsync($"Se dio de baja lógica el ejemplar {id}.", id);
        return Ok(new { message = "Ejemplar eliminado lógicamente (soft delete)." });
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("shelves")]
    public async Task<ActionResult<IEnumerable<ShelfDto>>> GetShelves()
    {
        var shelves = await bookService.GetShelvesAsync();
        return Ok(shelves);
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("shelves/racks")]
    public async Task<ActionResult<IEnumerable<ShelfRackDto>>> GetShelfRacks()
    {
        var racks = await bookService.GetShelfRacksAsync();
        return Ok(racks);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPost("shelves")]
    public async Task<ActionResult<ShelfRackDto>> CreateShelf([FromBody] CreateShelfRequest req)
    {
        var (rack, error, isConflict) = await bookService.CreateShelfRackAsync(req);
        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        return Ok(rack);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPut("shelves/{rackNumber:int}")]
    public async Task<ActionResult<ShelfRackDto>> UpdateShelf(int rackNumber, [FromBody] UpdateShelfRequest req)
    {
        var (rack, error, isNotFound, isConflict) = await bookService.UpdateShelfRackAsync(rackNumber, req);
        if (isNotFound)
        {
            return NotFound(new { message = error });
        }
        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }
        return Ok(rack);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpDelete("shelves/{rackNumber:int}")]
    public async Task<IActionResult> DeleteShelf(int rackNumber)
    {
        var (deleted, error, isNotFound) = await bookService.DeleteShelfRackAsync(rackNumber);
        if (isNotFound)
        {
            return NotFound(new { message = error });
        }
        if (!deleted)
        {
            return BadRequest(new { message = error });
        }
        return Ok(new { message = $"Estante {rackNumber} eliminado correctamente." });
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("topics")]
    public async Task<ActionResult<IEnumerable<TopicDto>>> GetTopics()
    {
        var topics = await bookService.GetTopicsAsync();
        return Ok(topics);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPost("topics")]
    public async Task<ActionResult<TopicDto>> CreateTopic([FromBody] CreateTopicRequest req)
    {
        var (topic, error, isConflict) = await bookService.CreateTopicAsync(req);
        if (error is not null)
        {
            return isConflict
                ? Conflict(new { message = error })
                : BadRequest(new { message = error });
        }

        return Ok(topic);
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("publishers")]
    public async Task<ActionResult<IEnumerable<PublisherDto>>> GetPublishers()
    {
        var publishers = await bookService.GetPublishersAsync();
        return Ok(publishers);
    }

    [Authorize(Roles = "Bibliotecario")]
    [HttpPost("publishers")]
    public async Task<ActionResult<PublisherDto>> CreatePublisher([FromBody] CreatePublisherRequest req)
    {
        var (publisher, error) = await bookService.GetOrCreatePublisherAsync(req);
        if (error is not null || publisher is null)
        {
            return BadRequest(new { message = error ?? "El nombre de la editorial es obligatorio." });
        }

        return Ok(publisher);
    }

    [Authorize(Roles = "Bibliotecario,Lector")]
    [HttpGet("statuses")]
    public async Task<ActionResult<IEnumerable<BookStatusDto>>> GetStatuses()
    {
        var statuses = await bookService.GetStatusesAsync();
        return Ok(statuses);
    }
}
