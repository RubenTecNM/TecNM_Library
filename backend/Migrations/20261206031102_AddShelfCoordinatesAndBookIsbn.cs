using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace TecNM.Api.Migrations
{
    /// <inheritdoc />
    public partial class AddShelfCoordinatesAndBookIsbn : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                ALTER TABLE shelf ADD COLUMN IF NOT EXISTS estante_number integer NOT NULL DEFAULT 0;
                ALTER TABLE shelf ADD COLUMN IF NOT EXISTS column_number integer NOT NULL DEFAULT 0;
                ALTER TABLE shelf ADD COLUMN IF NOT EXISTS level_number integer NOT NULL DEFAULT 0;

                UPDATE shelf
                SET
                    estante_number = COALESCE(NULLIF(split_part(regexp_replace(trim(name), '^Estante\s+', '', 'i'), '.', 1), ''), '0')::integer,
                    column_number  = COALESCE(NULLIF(split_part(regexp_replace(trim(name), '^Estante\s+', '', 'i'), '.', 2), ''), '0')::integer,
                    level_number   = COALESCE(NULLIF(split_part(regexp_replace(trim(name), '^Estante\s+', '', 'i'), '.', 3), ''), '0')::integer
                WHERE estante_number = 0 AND column_number = 0 AND level_number = 0;

                CREATE UNIQUE INDEX IF NOT EXISTS "IX_shelf_estante_number_column_number_level_number"
                    ON shelf (estante_number, column_number, level_number);

                ALTER TABLE book ADD COLUMN IF NOT EXISTS isbn character varying(13);
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                DROP INDEX IF EXISTS "IX_shelf_estante_number_column_number_level_number";
                ALTER TABLE shelf DROP COLUMN IF EXISTS estante_number;
                ALTER TABLE shelf DROP COLUMN IF EXISTS column_number;
                ALTER TABLE shelf DROP COLUMN IF EXISTS level_number;
                ALTER TABLE book DROP COLUMN IF EXISTS isbn;
                """);
        }
    }
}
