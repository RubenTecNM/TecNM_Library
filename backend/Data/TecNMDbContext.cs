using System.Collections;
using Microsoft.EntityFrameworkCore;
using TecNM.Api.Features.Audit;
using TecNM.Api.Features.Books;

namespace TecNM.Api.Data;

public sealed class TecNMDbContext(DbContextOptions<TecNMDbContext> options) : DbContext(options)
{
    public DbSet<Book> Books => Set<Book>();
    public DbSet<BookStatus> BookStatuses => Set<BookStatus>();
    public DbSet<Shelf> Shelves => Set<Shelf>();
    public DbSet<Author> Authors => Set<Author>();
    public DbSet<Publisher> Publishers => Set<Publisher>();
    public DbSet<Topic> Topics => Set<Topic>();
    public DbSet<Role> Roles => Set<Role>();
    public DbSet<UserAccess> UserAccesses => Set<UserAccess>();
    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();
    public DbSet<Loan> Loans => Set<Loan>();
    public DbSet<BookAuthor> BookAuthors => Set<BookAuthor>();
    public DbSet<BookTopic> BookTopics => Set<BookTopic>();
    public DbSet<Service> Services => Set<Service>();
    public DbSet<Major> Majors => Set<Major>();
    public DbSet<Visit> Visits => Set<Visit>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // BookStatus
        modelBuilder.Entity<BookStatus>(entity =>
        {
            entity.ToTable("bookstatus");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(50).IsRequired();
            ConfigureAuditFields(entity);
        });

        // Shelf
        modelBuilder.Entity<Shelf>(entity =>
        {
            entity.ToTable("shelf");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(100).IsRequired();
            entity.Property(e => e.EstanteNumber).HasColumnName("estante_number").IsRequired();
            entity.Property(e => e.ColumnNumber).HasColumnName("column_number").IsRequired();
            entity.Property(e => e.LevelNumber).HasColumnName("level_number").IsRequired();
            entity.HasIndex(e => new { e.EstanteNumber, e.ColumnNumber, e.LevelNumber }).IsUnique();
            ConfigureAuditFields(entity);
        });

        // Author
        modelBuilder.Entity<Author>(entity =>
        {
            entity.ToTable("author");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(100).IsRequired();
            entity.Property(e => e.LastName).HasColumnName("lastname").HasMaxLength(100).IsRequired();
            ConfigureAuditFields(entity);
        });

        // Publisher (catálogo normalizado de editoriales)
        modelBuilder.Entity<Publisher>(entity =>
        {
            entity.ToTable("publisher");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(100).IsRequired();
            entity.HasIndex(e => e.Name).IsUnique();
            ConfigureAuditFields(entity);
        });

        // Topic
        modelBuilder.Entity<Topic>(entity =>
        {
            entity.ToTable("topic");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(100).IsRequired();
            ConfigureAuditFields(entity);
        });

        // Role
        modelBuilder.Entity<Role>(entity =>
        {
            entity.ToTable("role");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(50).IsRequired();
            entity.HasIndex(e => e.Name).IsUnique();
            entity.Property(e => e.Description).HasColumnName("description").HasMaxLength(255);
            ConfigureAuditFields(entity);
        });

        // UserAccess (correo institucional -> rol)
        modelBuilder.Entity<UserAccess>(entity =>
        {
            entity.ToTable("user_access");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Email).HasColumnName("email").HasMaxLength(150).IsRequired();
            entity.HasIndex(e => e.Email).IsUnique();
            entity.Property(e => e.RoleId).HasColumnName("role_id").HasDefaultValue(3);

            entity.HasOne(e => e.Role)
                  .WithMany()
                  .HasForeignKey(e => e.RoleId)
                  .OnDelete(DeleteBehavior.Restrict);

            ConfigureAuditFields(entity);
            entity.HasQueryFilter(e => e.IdStatus);
        });

        // AuditLog (tabla particionada gestionada por database.sql; mapeo de solo lectura)
        modelBuilder.Entity<AuditLog>(entity =>
        {
            entity.HasNoKey();
            entity.ToTable("auditlog");
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.TableName).HasColumnName("table_name").HasMaxLength(60);
            entity.Property(e => e.RecordId).HasColumnName("record_id");
            entity.Property(e => e.Operation).HasColumnName("operation").HasMaxLength(15);
            entity.Property(e => e.InstitutionalUserId).HasColumnName("institutional_user_id");
            entity.Property(e => e.ActorId).HasColumnName("actor_id").HasMaxLength(80);
            entity.Property(e => e.ActorName).HasColumnName("actor_name").HasMaxLength(200);
            entity.Property(e => e.ActorEmail).HasColumnName("actor_email").HasMaxLength(200);
            entity.Property(e => e.DbUser).HasColumnName("db_user").HasMaxLength(60);
            entity.Property(e => e.OperationDate).HasColumnName("operation_date");
            entity.Property(e => e.OldData).HasColumnName("old_data").HasColumnType("jsonb");
            entity.Property(e => e.NewData).HasColumnName("new_data").HasColumnType("jsonb");
        });

        // Book
        modelBuilder.Entity<Book>(entity =>
        {
            entity.ToTable("book");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Title).HasColumnName("title").HasMaxLength(255).IsRequired();
            entity.Property(e => e.Note).HasColumnName("note");
            entity.Property(e => e.Author).HasColumnName("author").HasMaxLength(255);
            entity.Property(e => e.Edition).HasColumnName("edition").HasMaxLength(100).IsRequired();
            entity.Property(e => e.PublisherId).HasColumnName("publisher_id");
            entity.Property(e => e.Folio).HasColumnName("folio").HasMaxLength(50).IsRequired();
            entity.Property(e => e.Isbn).HasColumnName("isbn").HasMaxLength(13);
            entity.Property(e => e.Dewey).HasColumnName("dewey").HasMaxLength(50).IsRequired();
            entity.Property(e => e.Cutter).HasColumnName("cutter").HasMaxLength(50).IsRequired();
            entity.Property(e => e.StatusId).HasColumnName("status_id");
            entity.Property(e => e.ShelfId).HasColumnName("shelf_id");

            entity.HasOne(e => e.Status)
                  .WithMany(s => s.Books)
                  .HasForeignKey(e => e.StatusId);

            entity.HasOne(e => e.Shelf)
                  .WithMany(s => s.Books)
                  .HasForeignKey(e => e.ShelfId);

            entity.HasOne(e => e.Publisher)
                  .WithMany(p => p.Books)
                  .HasForeignKey(e => e.PublisherId)
                  .OnDelete(DeleteBehavior.Restrict);

            ConfigureAuditFields(entity);
            entity.HasQueryFilter(e => e.IdStatus);
        });

        // Loan
        modelBuilder.Entity<Loan>(entity =>
        {
            entity.ToTable("loan");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.LoanFolio).HasColumnName("loan_folio").HasMaxLength(20);
            entity.HasIndex(e => e.LoanFolio).IsUnique();
            entity.Property(e => e.BookId).HasColumnName("book_id");
            entity.Property(e => e.ExternalUserId).HasColumnName("external_user_id");
            entity.Property(e => e.StartDate).HasColumnName("startdate").HasColumnType("date");
            entity.Property(e => e.DueDate).HasColumnName("duedate").HasColumnType("date");
            entity.Property(e => e.ReturnDate).HasColumnName("returndate").HasColumnType("date");
            entity.Property(e => e.Responsible).HasColumnName("responsible").HasMaxLength(150).IsRequired();

            entity.HasOne(e => e.Book)
                  .WithMany(b => b.Loans)
                  .HasForeignKey(e => e.BookId);

            ConfigureAuditFields(entity);
            entity.HasQueryFilter(e => e.IdStatus);
        });

        // Book_Author
        modelBuilder.Entity<BookAuthor>(entity =>
        {
            entity.ToTable("book_author");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.BookId).HasColumnName("book_id");
            entity.Property(e => e.AuthorId).HasColumnName("author_id");

            entity.HasOne(e => e.Book)
                  .WithMany(b => b.BookAuthors)
                  .HasForeignKey(e => e.BookId);

            entity.HasOne(e => e.Author)
                  .WithMany(a => a.BookAuthors)
                  .HasForeignKey(e => e.AuthorId);

            ConfigureAuditFields(entity);
        });

        // Book_Topic
        modelBuilder.Entity<BookTopic>(entity =>
        {
            entity.ToTable("book_topic");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.BookId).HasColumnName("book_id");
            entity.Property(e => e.TopicId).HasColumnName("topic_id");

            entity.HasOne(e => e.Book)
                  .WithMany(b => b.BookTopics)
                  .HasForeignKey(e => e.BookId);

            entity.HasOne(e => e.Topic)
                  .WithMany(t => t.BookTopics)
                  .HasForeignKey(e => e.TopicId);

            ConfigureAuditFields(entity);
        });

        // Service
        modelBuilder.Entity<Service>(entity =>
        {
            entity.ToTable("service");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(100).IsRequired();
            entity.HasIndex(e => e.Name).IsUnique();
            entity.Property(e => e.Description).HasColumnName("description").HasMaxLength(255);
            ConfigureAuditFields(entity);
        });

        // Major
        modelBuilder.Entity<Major>(entity =>
        {
            entity.ToTable("major");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.Name).HasColumnName("name").HasMaxLength(100).IsRequired();
            entity.HasIndex(e => e.Name).IsUnique();
            ConfigureAuditFields(entity);
            entity.HasQueryFilter(e => e.IdStatus);
        });

        // Visit
        modelBuilder.Entity<Visit>(entity =>
        {
            entity.ToTable("visit");
            entity.HasKey(e => e.Id);
            entity.Property(e => e.Id).HasColumnName("id");
            entity.Property(e => e.VisitorName).HasColumnName("visitor_name").HasMaxLength(150).IsRequired();
            entity.Property(e => e.VisitorType).HasColumnName("visitor_type").HasMaxLength(20).HasDefaultValue("Alumno").IsRequired();
            entity.Property(e => e.Gender).HasColumnName("gender").HasMaxLength(20).IsRequired();
            entity.Property(e => e.MajorId).HasColumnName("major_id");
            entity.Property(e => e.LibrarianExternalId).HasColumnName("librarian_external_id");
            entity.Property(e => e.ServiceId).HasColumnName("service_id");
            entity.Property(e => e.EntryDate).HasColumnName("entrydate").HasColumnType("timestamp without time zone");
            entity.Property(e => e.Shift).HasColumnName("shift").HasMaxLength(20).HasDefaultValue("Matutino").IsRequired();
            entity.Property(e => e.Notes).HasColumnName("notes");

            entity.HasOne(e => e.Major)
                  .WithMany(m => m.Visits)
                  .HasForeignKey(e => e.MajorId)
                  .OnDelete(DeleteBehavior.Restrict);

            entity.HasOne(e => e.Service)
                  .WithMany(s => s.Visits)
                  .HasForeignKey(e => e.ServiceId);

            entity.HasIndex(e => new { e.ServiceId, e.EntryDate }).HasDatabaseName("idx_visit_service_entry");
            entity.HasIndex(e => new { e.VisitorType, e.EntryDate }).HasDatabaseName("idx_visit_type_entry");

            ConfigureAuditFields(entity);
            entity.HasQueryFilter(e => e.IdStatus);
        });
    }

    private static void ConfigureAuditFields<T>(Microsoft.EntityFrameworkCore.Metadata.Builders.EntityTypeBuilder<T> entity) where T : class
    {
        entity.Property<int>("IdUserCreate").HasColumnName("idusercreate");
        entity.Property<DateTime>("DateCreate").HasColumnName("datecreate");
        entity.Property<int?>("IdUserUpdate").HasColumnName("iduserupdate");
        entity.Property<DateTime?>("DateUpdate").HasColumnName("dateupdate");
        entity.Property<int?>("IdUserDelete").HasColumnName("iduserdelete");
        entity.Property<DateTime?>("DateDelete").HasColumnName("datedelete");

        entity.Property<bool>("IdStatus")
              .HasColumnName("idstatus")
              .HasConversion(
                  v => new BitArray(new[] { v }),
                  v => v != null && v.Length > 0 && v[0]);
    }
}
