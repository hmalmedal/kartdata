# kartdata

<!-- badges: start -->
[![R-CMD-check](https://github.com/hmalmedal/kartdata/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/hmalmedal/kartdata/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

Én R-klient for Kartverkets topografiske N-serie: N50, N100, N250, N500,
N1000, N2000 og N5000. Pakken distribuerer ingen kartdata. Filene hentes
direkte fra Geonorge, caches hos brukeren og leses som `sf`-objekter ved behov.

## Installasjon

```r
install.packages("remotes")  # hvis remotes ikke er installert
remotes::install_github("hmalmedal/kartdata", build_vignettes = TRUE)
```

## Kom i gang

```r
library(kartdata)

n_products()
n_layers("N1000")
veg <- n_get("Veglenke", "N1000")
plot(sf::st_geometry(veg))
```

Første kall laster ned og pakker ut originalarkivet i brukerens cache, utenfor
prosjektet og Git. Bare ønsket lag leses til R. Standardvalget er hele Norge
i EPSG:25833; velg for eksempel `area = "Oslo"` for et mindre publisert område.
Særlig N50 kan kreve betydelig diskplass og nedlastingstid. Senere kall
gjenbruker cache; bruk `refresh = "check"` for å se etter oppdaterte data.

## Veiledninger

- [Kom i gang](https://hmalmedal.github.io/kartdata/articles/kartdata.html):
  velge serie, område, koordinatsystem og lag.
- [Koroplet – fra prosenttabell til kommunekart](https://hmalmedal.github.io/kartdata/articles/koroplet.html)
  viser hvordan du kobler SSB-tall til kommunegrenser og tegner et kart over Troms.
- [Cache, oppdatering og ytelse](https://hmalmedal.github.io/kartdata/articles/cache.html):
  bruk uten nett, minnecache, framdrift og feilsøking.
- [Forstå kartdataene](https://hmalmedal.github.io/kartdata/articles/data-og-formater.html):
  formater, attributter og datavask.
- [Funksjonsreferanse](https://hmalmedal.github.io/kartdata/reference/index.html):
  argumenter og returverdier.
- [Arkitektur og utvikling](https://github.com/hmalmedal/kartdata/blob/master/docs/architecture.md):
  tekniske valg, historikk og tester.

## Kreditering og lisens

Pakkekoden er GPL (>= 3). Kartverkets data har separat lisens:
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Krediter **© Kartverket**, lenk til lisensen og opplys om egne endringer.
Se [Kartverkets bruksvilkår](https://www.kartverket.no/api-og-data/vilkar-for-bruk).
