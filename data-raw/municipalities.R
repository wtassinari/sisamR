# Build data/sisam_municipalities.rda from the list published on the SISAM portal.
# Run from the package root: Rscript data-raw/municipalities.R
url <- "https://data.inpe.br/queimadas/sisam/static/data/municipios.csv"
raw <- utils::read.csv(url, stringsAsFactors = FALSE, encoding = "UTF-8")
stopifnot(all(c("CD_MUN", "NM_MUN", "SIGLA_UF") %in% names(raw)))
states <- c(AC = "Acre", AL = "Alagoas", AP = "Amapá", AM = "Amazonas",
            BA = "Bahia", CE = "Ceará", DF = "Distrito Federal",
            ES = "Espírito Santo", GO = "Goiás", MA = "Maranhão",
            MT = "Mato Grosso", MS = "Mato Grosso do Sul", MG = "Minas Gerais",
            PA = "Pará", PB = "Paraíba", PR = "Paraná", PE = "Pernambuco",
            PI = "Piauí", RJ = "Rio de Janeiro", RN = "Rio Grande do Norte",
            RS = "Rio Grande do Sul", RO = "Rondônia", RR = "Roraima",
            SC = "Santa Catarina", SP = "São Paulo", SE = "Sergipe",
            TO = "Tocantins")
sisam_municipalities <- data.frame(
  code         = as.character(raw$CD_MUN),
  municipality = raw$NM_MUN,
  state        = unname(states[raw$SIGLA_UF]),
  uf           = raw$SIGLA_UF,
  stringsAsFactors = FALSE
)
sisam_municipalities <- sisam_municipalities[order(sisam_municipalities$state,
                                                   sisam_municipalities$municipality), ]
rownames(sisam_municipalities) <- NULL
usethis_compress <- getOption("sisamR.data_compress", "xz")
save(sisam_municipalities, file = "data/sisam_municipalities.rda",
     compress = usethis_compress, version = 2)
cat("Rows:", nrow(sisam_municipalities), "| missing states:",
    sum(is.na(sisam_municipalities$state)), "\n")
