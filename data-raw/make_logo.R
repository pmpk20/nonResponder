# nonResponder hex logo: respondents across three panel waves. Some drop out between
# waves (hollow), and one current respondent is flagged as at risk of dropping out (amber).
# Sister design to the surveyBurden and surveyQC logos.
# Run from the package root: Rscript data-raw/make_logo.R  -> man/figures/logo.png
library(grid)
png("man/figures/logo.png", width = 518, height = 600, res = 144, bg = "transparent")
grid.newpage()
pushViewport(viewport(xscale = c(-1, 1), yscale = c(-1.1547, 1.1547)))
angle <- seq(90, 450, by = 60) * pi / 180
hex <- function(r) list(x = r * cos(angle), y = r * sin(angle) * 1.1547)
grid.polygon(hex(0.99)$x, hex(0.99)$y, default.units = "native", gp = gpar(fill = "#E0614F", col = NA))
grid.polygon(hex(0.93)$x, hex(0.93)$y, default.units = "native", gp = gpar(fill = "#1F4A3D", col = NA))
person <- function(x, y, state) {
  fill <- switch(state, in_wave = "#FFFFFF", gone = NA, risk = "#F2B134")
  col <- if (state == "gone") "#7FA394" else NA
  grid.circle(x, y + 0.045, r = 0.035, default.units = "native", gp = gpar(fill = fill, col = col, lwd = 2.5))
  grid.roundrect(x, y - 0.035, width = 0.09, height = 0.07, default.units = "native",
                 r = unit(0.4, "snpc"), gp = gpar(fill = fill, col = col, lwd = 2.5))
}
ys <- c(0.48, 0.24, 0.0, -0.24)
waves <- list(c("in_wave", "in_wave", "in_wave", "in_wave"),
              c("in_wave", "gone", "in_wave", "in_wave"),
              c("in_wave", "gone", "risk", "gone"))
xs <- c(-0.45, 0, 0.45)
for (w in 1:3) for (k in 1:4) person(xs[w], ys[k], waves[[w]][k])
arrow_gp <- gpar(col = "#7FA394", lwd = 3, fill = "#7FA394")
for (w in 1:2) grid.lines(c(xs[w] + 0.1, xs[w + 1] - 0.1), c(0.62, 0.62), default.units = "native",
                          arrow = arrow(length = unit(0.05, "npc"), type = "closed"), gp = arrow_gp)
grid.text("nonResponder", 0, -0.66, default.units = "native", gp = gpar(col = "#FFFFFF", fontsize = 20, fontface = "bold"))
dev.off()
