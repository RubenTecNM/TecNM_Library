using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace TecNM.Api.Migrations
{
    /// <inheritdoc />
    public partial class AddLoanFolioToLoan : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "loan_folio",
                table: "loan",
                type: "character varying(20)",
                maxLength: 20,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_loan_loan_folio",
                table: "loan",
                column: "loan_folio",
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_loan_loan_folio",
                table: "loan");

            migrationBuilder.DropColumn(
                name: "loan_folio",
                table: "loan");
        }
    }
}
