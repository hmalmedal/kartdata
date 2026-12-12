test_that("an unreadable FGDB schema leaves the previous archive usable offline", {
  skip_if_not("OpenFileGDB" %in% sf::st_drivers()$name)
  cache <- tempfile()
  good <- small_archive("FGDB")
  bad <- small_archive("FGDB", with_objtype = FALSE)
  on.exit(unlink(c(cache, good, bad), recursive = TRUE))
  archive <- good
  mock_discovery()
  local_mocked_bindings(http_get = function(url, path) file.copy(archive, path))
  first <- n_get("Veglenke", cache_dir = cache)
  archive <- bad
  expect_error(suppressWarnings(n_layers(cache_dir = cache, refresh = "force")),
               "Cannot discover FGDB|missing objtype")
  local_mocked_bindings(http_get = function(...) stop("offline"))
  expect_identical(n_get("Veglenke", cache_dir = cache, memory_cache = FALSE), first)
})

test_that("auto remembers format switches even when the selected archive is cached", {
  skip_if_not("OpenFileGDB" %in% sf::st_drivers()$name)
  cache <- tempfile()
  fgdb <- small_archive("FGDB")
  gml <- small_archive()
  on.exit(unlink(c(cache, fgdb, gml), recursive = TRUE))
  available <- "FGDB"
  local_mocked_bindings(
    feed_xml = function(url) if (url == service_feed) service_fixture(available) else file_fixture(),
    http_get = function(url, path) file.copy(if (available == "FGDB") fgdb else gml, path))
  layers <- function(...) n_layers(cache_dir = cache, ...)
  first <- layers()
  expect_true("Bane" %in% first)
  available <- "GML"
  second <- layers(refresh = "check")
  expect_false("Bane" %in% second)
  n_cache_clear(cache_dir = cache, memory_only = TRUE)
  expect_identical(layers(format = "FGDB"), first)
  expect_identical(layers(), second)
  local_mocked_bindings(http_get = function(...) stop("unexpected download"))
  available <- "FGDB"
  expect_identical(layers(refresh = "check"), first)
  expect_identical(layers(), first)
  available <- "GML"
  expect_identical(layers(refresh = "check"), second)
  expect_identical(layers(), second)
})

test_that("GML cache reuses offline, updates transactionally and clears selectively", {
  archive <- small_archive()
  cache <- tempfile("kartdata-cache-")
  on.exit(unlink(c(cache, archive), recursive = TRUE))
  downloads <- 0L
  version <- "2026-09-26T23:52:40"
  local_mocked_bindings(
    discover = function(sel) c(sel[c("series", "area", "epsg")], list(format = "GML", feed = service_feed,
      url = "https://nedlasting.geonorge.no/fixture.zip", updated = version)),
    http_get = function(url, path = NULL) { downloads <<- downloads + 1L; file.copy(archive, path); invisible(NULL) })
  old_wd <- setwd(dirname(cache))
  on.exit(setwd(old_wd), add = TRUE)
  expect_true("Veglenke" %in% n_layers(cache_dir = basename(cache), format = "GML"))
  setwd(old_wd)
  expect_s3_class(n_get("Veglenke", cache_dir = cache, format = "GML"), "sf")
  expect_equal(downloads, 1L)
  n_layers(cache_dir = cache, format = "GML", refresh = "check")
  expect_equal(downloads, 1L)
  expect_false(n_cache_info(cache_dir = cache, check = TRUE)$update_available)
  version <- "2026-09-28T00:00:00"
  expect_true(n_cache_info(cache_dir = cache, check = TRUE)$update_available)
  n_layers(cache_dir = cache, format = "GML", refresh = "check")
  expect_equal(downloads, 2L)
  n_layers(cache_dir = cache, format = "GML", refresh = "force")
  expect_equal(downloads, 3L)
  expect_true(n_cache_info(cache_dir = cache, verify = TRUE)$valid)
  local_mocked_bindings(discover = function(...) stop("offline"), http_get = function(...) stop("offline"))
  expect_s3_class(n_get("Veglenke", cache_dir = cache, format = "GML"), "sf")
  expect_error(n_get("no-such-layer", cache_dir = cache, format = "GML"), "Available layers.*Veglenke")
  expect_error(n_layers(cache_dir = cache, format = "GML", refresh = "force"), "offline")
  expect_true(n_cache_info(cache_dir = cache)$valid)
  unrelated <- file.path(cache, "keep.txt")
  writeLines("keep", unrelated)
  expect_length(n_cache_clear("N50", cache), 0)
  expect_length(n_cache_clear("N1000", cache), 1)
  expect_true(file.exists(unrelated))
  expect_equal(nrow(n_cache_info(cache_dir = cache)), 0)
})

test_that("physical and filtered reads preserve 64-bit identifiers", {
  source <- tempfile(fileext = ".geojson")
  on.exit(unlink(source))
  writeLines(paste0('{"type":"FeatureCollection","name":"roads","features":[{"type":"Feature",',
                    '"properties":{"id64":9007199254740993,"objtype":"Veglenke"},',
                    '"geometry":{"type":"Point","coordinates":[0,0]}}]}'), source)
  index <- data.frame(layer = c("roads", "Veglenke"), physical = "roads",
                      source = source, filter = c(NA, "Veglenke"))
  local_mocked_bindings(cached_layer_index = function(...) index)
  for (layer in index$layer) {
    result <- read_layer(layer, list(format = "FGDB"), FALSE)
    expect_identical(result$id64, "9007199254740993")
  }
})

test_that("corrupt downloads never replace good cache; incomplete cache is reported", {
  archive <- small_archive()
  cache <- tempfile("kartdata-cache-")
  on.exit(unlink(c(cache, archive), recursive = TRUE))
  local_mocked_bindings(discover = function(sel) c(sel[c("series", "area", "epsg")],
    list(format = "GML", feed = service_feed, url = "https://nedlasting.geonorge.no/fixture.zip", updated = "v1")),
    http_get = function(url, path) file.copy(archive, path))
  n_layers(cache_dir = cache, format = "GML")
  local_mocked_bindings(http_get = function(url, path) writeLines("broken", path))
  expect_error(n_layers(cache_dir = cache, format = "GML", refresh = "force"), "ZIP")
  expect_true(n_cache_info(cache_dir = cache)$valid)
  path <- n_cache_info(cache_dir = cache)$path
  writeLines("broken", file.path(path, "original.zip"))
  expect_false(n_cache_info(cache_dir = cache)$valid)
  expect_error(n_layers(cache_dir = cache, format = "GML"), "Corrupt or incomplete cache")
  expect_true(all(!safe_members(c("../bad", "C:/bad", "/bad", "a/../../bad", "..\\bad"))))
})

test_that("FGDB object types use selective SQL and preserve original attributes", {
  skip_if_not("OpenFileGDB" %in% sf::st_drivers()$name)
  archive <- small_archive("FGDB")
  cache <- tempfile("kartdata-cache-")
  on.exit(unlink(c(cache, archive), recursive = TRUE))
  local_mocked_bindings(discover = function(sel) c(sel[c("series", "area", "epsg")],
    list(format = "FGDB", feed = service_feed, url = "https://nedlasting.geonorge.no/fixture.zip", updated = "v1")),
    http_get = function(url, path) file.copy(archive, path))
  expect_true(all(c("Veglenke", "Bane") %in% n_layers(cache_dir = cache)))
  veg <- n_get("Veglenke", cache_dir = cache)
  expect_equal(nrow(veg), 1)
  expect_equal(veg$objtype, "Veglenke")
  expect_equal(veg$kommunenummer, "0301")
  expect_equal(sf::st_crs(veg)$epsg, 25833)
  expect_equal(nrow(n_get("N1000_Samferdsel_senterlinje", cache_dir = cache)), 2)
})
