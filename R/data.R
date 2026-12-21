#' Brazilian municipalities covered by SISAM
#'
#' List of the municipalities available in SISAM, copied from the portal file
#' `static/data/municipios.csv` (last updated on 2026-12-20). Used internally
#' to resolve names and IBGE codes; see [sisam_municipalities()] for a
#' user-friendly filter.
#'
#' @format A data frame with 5,573 rows and 4 columns:
#' \describe{
#'   \item{`code`}{IBGE municipality code (7 digits, character).}
#'   \item{`municipality`}{Municipality name, as written by SISAM.}
#'   \item{`state`}{State name.}
#'   \item{`uf`}{Two-letter state code.}
#' }
#' @source \url{https://data.inpe.br/queimadas/sisam/}
"sisam_municipalities"
