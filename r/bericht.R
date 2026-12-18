#!/usr/bin/env Rscript
#
# bericht.R — Erzeugt einen PDF-Bericht (Tabellen, Balken, Histogramme) aus der
# von analyse.py erzeugten ergebnis.json.
#
# Grafiken im Stil eines Fachartikels (z. B. JAMIA): dezent gehaltene Balken,
# klare schwarze Achsen, keine unnötigen Gitterlinien, englische Beschriftung.
# Besonderheiten:
#   * Altersverteilung ist nach Altersklasse (Altersgruppe) sortiert, nicht nach
#     Häufigkeit.
#   * Liegezeit wird mit VERTIKALEN Balken dargestellt.
#   * Alle Beschriftungen innerhalb der Grafiken sind Englisch.
#
# Aufruf:
#   Rscript bericht.R [pfad/zu/ergebnis.json] [pfad/zum/ausgabe.pdf]
#
# Benötigte Pakete: jsonlite, ggplot2, gridExtra

suppressMessages({
  for (p in c("jsonlite", "ggplot2", "gridExtra")) {
    if (!requireNamespace(p, quietly = TRUE)) {
      install.packages(p, repos = "https://cloud.r-project.org", quiet = TRUE)
    }
    library(p, character.only = TRUE)
  }
})

# ---------------------------------------------------------------------------
# Fachabteilungsschluessel — Codelabels
# ---------------------------------------------------------------------------
# Quelle: de.basisprofil.r4 1.5.0 (fhir.de):
#   CodeSystem-Fachabteilungsschluessel(-erweitert).json
# Die Labels werden als Klammerausdruck hinter dem Code angezeigt,
# z. B. "2700 (Augenheilkunde)". Neuere ergebnis.json-Dateien liefern das
# Label direkt im Feld fachabteilungen.top10[].label; diese eingebettete
# Tabelle dient als Rückfallebene für ältere Ausgaben.
FA_LABELS <- c(
  "0100" = "Innere Medizin",
  "0200" = "Geriatrie",
  "0300" = "Kardiologie",
  "0400" = "Nephrologie",
  "0500" = "Hämatologie und internistische Onkologie",
  "0600" = "Endokrinologie",
  "0700" = "Gastroenterologie",
  "0800" = "Pneumologie",
  "0900" = "Rheumatologie",
  "1000" = "Pädiatrie",
  "1100" = "Kinderkardiologie",
  "1200" = "Neonatologie",
  "1300" = "Kinderchirurgie",
  "1400" = "Lungen- und Bronchialheilkunde",
  "1500" = "Allgemeine Chirurgie",
  "1600" = "Unfallchirurgie",
  "1700" = "Neurochirurgie",
  "1800" = "Gefäßchirurgie",
  "1900" = "Plastische Chirurgie",
  "2000" = "Thoraxchirurgie",
  "2100" = "Herzchirurgie",
  "2200" = "Urologie",
  "2300" = "Orthopädie",
  "2400" = "Frauenheilkunde und Geburtshilfe",
  "2500" = "Geburtshilfe",
  "2600" = "Hals-, Nasen-, Ohrenheilkunde",
  "2700" = "Augenheilkunde",
  "2800" = "Neurologie",
  "2900" = "Allgemeine Psychiatrie",
  "3000" = "Kinder- und Jugendpsychiatrie",
  "3100" = "Psychosomatik/Psychotherapie",
  "3200" = "Nuklearmedizin",
  "3300" = "Strahlenheilkunde",
  "3400" = "Dermatologie",
  "3500" = "Zahn- und Kieferheilkunde, Mund- und Kieferchirurgie",
  "3600" = "Intensivmedizin",
  "2316" = "Orthopädie und Unfallchirurgie",
  "2425" = "Frauenheilkunde",
  "3700" = "Sonstige Fachabteilung",
  "0102" = "Innere Medizin/Schwerpunkt Geriatrie",
  "0103" = "Innere Medizin/Schwerpunkt Kardiologie",
  "0104" = "Innere Medizin/Schwerpunkt Nephrologie",
  "0105" = "Innere Medizin/Schwerpunkt Hämatologie und internistische Onkologie",
  "0106" = "Innere Medizin/Schwerpunkt Endokrinologie",
  "0107" = "Innere Medizin/Schwerpunkt Gastroenterologie",
  "0108" = "Innere Medizin/Schwerpunkt Pneumologie",
  "0109" = "Innere Medizin/Schwerpunkt Rheumatologie",
  "0114" = "Innere Medizin/Schwerpunkt Lungen- und Bronchialheilkunde",
  "0150" = "Innere Medizin/Tumorforschung",
  "0151" = "Innere Medizin/Schwerpunkt Coloproktologie",
  "0152" = "Innere Medizin/Schwerpunkt Infektionskrankheiten",
  "0153" = "Innere Medizin/Schwerpunkt Diabetes",
  "0154" = "Innere Medizin/Schwerpunkt Naturheilkunde",
  "0156" = "Innere Medizin/Schwerpunkt Schlaganfallpatienten",
  "0224" = "Geriatrie/Schwerpunkt Frauenheilkunde",
  "0260" = "Geriatrie/Tagesklinik (für teilstationäre Pflegesätze)",
  "0261" = "Geriatrie/Nachtklinik (für teilstationäre Pflegesätze)",
  "0410" = "Nephrologie/Schwerpunkt Pädiatrie",
  "0436" = "Nephrologie/Intensivmedizin",
  "0510" = "Hämatologie und internistische Onkologie/Schwerpunkt Pädiatrie",
  "0524" = "Hämatologie und internistische Onkologie/Schwerpunkt Frauenheilkunde",
  "0533" = "Hämatologie und internistische Onkologie/Schwerpunkt Strahlenheilkunde",
  "0607" = "Endokrinologie/Schwerpunkt Gastroenterologie",
  "0610" = "Endokrinologie/Schwerpunkt Pädiatrie",
  "0706" = "Gastroenterologie/Schwerpunkt Endokrinologie",
  "0710" = "Gastroenterologie/Schwerpunkt Pädiatrie",
  "0910" = "Rheumatologie/Schwerpunkt Pädiatrie",
  "1004" = "Pädiatrie/Schwerpunkt Nephrologie",
  "1005" = "Pädiatrie/Schwerpunkt Hämatologie und internistische Onkologie",
  "1006" = "Pädiatrie/Schwerpunkt Endokrinologie",
  "1007" = "Pädiatrie/Schwerpunkt Gastroenterologie",
  "1009" = "Pädiatrie/Schwerpunkt Rheumatologie",
  "1011" = "Pädiatrie/Schwerpunkt Kinderkardiologie",
  "1012" = "Pädiatrie/Schwerpunkt Neonatologie",
  "1014" = "Pädiatrie/Schwerpunkt Lungen- und Bronchialheilkunde",
  "1028" = "Pädiatrie/Schwerpunkt Kinderneurologie",
  "1050" = "Pädiatrie/Schwerpunkt Perinatalmedizin",
  "1051" = "Langzeitbereich Kinder",
  "1136" = "Kinderkardiologie/Schwerpunkt Intensivmedizin",
  "1410" = "Lungen- und Bronchialheilkunde/Schwerpunkt Pädiatrie",
  "1513" = "Allgemeine Chirurgie/Schwerpunkt Kinderchirurgie",
  "1516" = "Allgemeine Chirurgie/Schwerpunkt Unfallchirurgie",
  "1518" = "Allgemeine Chirurgie/Schwerpunkt Gefäßchirurgie",
  "1519" = "Allgemeine Chirurgie/Schwerpunkt Plastische Chirurgie",
  "1520" = "Allgemeine Chirurgie/Schwerpunkt Thoraxchirurgie",
  "1523" = "Chirurgie/Schwerpunkt Orthopädie",
  "1536" = paste0("Allgemeine Chirurgie/Intensivmedizin (§ 13 Abs. 2 Satz 3, 2. Halbs. ",
                  "BPflV in der am 31.12.2003 geltenden Fassung)"),
  "1550" = "Allgemeine Chirurgie/Schwerpunkt Abdominal- und Gefäßchirurgie",
  "1551" = "Allgemeine Chirurgie/Schwerpunkt Handchirurgie",
  "2021" = "Thoraxchirurgie/Schwerpunkt Herzchirurgie",
  "2036" = "Thoraxchirurgie/Intensivmedizin",
  "2050" = "Thoraxchirurgie/Schwerpunkt Herzchirurgie Intensivmedizin",
  "2118" = "Herzchirurgie/Schwerpunkt Gefäßchirurgie",
  "2120" = "Herzchirurgie/Schwerpunkt Thoraxchirurgie",
  "2136" = paste0("Herzchirurgie/Intensivmedizin (§ 13 Abs. 2 Satz 3 2. Halbsatz ",
                  "BPflV in der am 31.12.2003 geltenden Fassung)"),
  "2150" = "Herzchirurgie/Schwerpunkt Thoraxchirurgie Intensivmedizin",
  "2309" = "Orthopädie/Schwerpunkt Rheumatologie",
  "2315" = "Orthopädie/Schwerpunkt Chirurgie",
  "2402" = "Frauenheilkunde/Schwerpunkt Geriatrie",
  "2405" = "Frauenheilkunde/Schwerpunkt Hämatologie und internistische Onkologie",
  "2406" = "Frauenheilkunde/Schwerpunkt Endokrinologie",
  "2810" = "Neurologie/Schwerpunkt Pädiatrie",
  "2851" = "Neurologie/Schwerpunkt Gerontologie",
  "2852" = "Neurologie/Schwerpunkt Neurologische Frührehabilitation",
  "2856" = "Neurologie/Schwerpunkt Schlaganfallpatienten",
  "2928" = "Allgemeine Psychiatrie/Schwerpunkt Neurologie",
  "2930" = "Allgemeine Psychiatrie/Schwerpunkt Kinder- und Jugendpsychiatrie",
  "2931" = "Allgemeine Psychiatrie/Schwerpunkt Psychosomatik/Psychotherapie",
  "2950" = "Allgemeine Psychiatrie/Schwerpunkt Suchtbehandlung",
  "2951" = "Allgemeine Psychiatrie/Schwerpunkt Gerontopsychiatrie",
  "2952" = "Allgemeine Psychiatrie/Schwerpunkt Forensische Behandlung",
  "2953" = "Allgemeine Psychiatrie/Schwerpunkt Suchtbehandlung, Tagesklinik",
  "2954" = "Allgemeine Psychiatrie/Schwerpunkt Suchtbehandlung, Nachtklinik",
  "2955" = "Allgemeine Psychiatrie/Schwerpunkt Gerontopsychiatrie, Tagesklinik",
  "2956" = "Allgemeine Psychiatrie/Schwerpunkt Gerontopsychiatrie, Nachtklinik",
  "2960" = "Allgemeine Psychiatrie/Tagesklinik (für teilstationäre Pflegesätze)",
  "2961" = "Allgemeine Psychiatrie/Nachtklinik (für teilstationäre Pflegesätze)",
  "3060" = "Kinder- und Jugendpsychiatrie/Tagesklinik (für teilstationäre Pflegesätze)",
  "3061" = "Kinder- und Jugendpsychiatrie/Nachtklinik (für teilstationäre Pflegesätze)",
  "3110" = "Psychosomatik/Psychotherapie/Schwerpunkt Kinder- und Jugendpsychosomatik",
  "3160" = "Psychosomatik/Psychotherapie/Tagesklinik (für teilstationäre Pflegesätze)",
  "3161" = "Psychosomatik/Psychotherapie/Nachtklinik (für teilstationäre Pflegesätze)",
  "3233" = "Nuklearmedizin/Schwerpunkt Strahlenheilkunde",
  "3305" = "Strahlenheilkunde/Schwerpunkt Hämatologie und internistische Onkologie",
  "3350" = "Strahlenheilkunde/Schwerpunkt Radiologie",
  "3460" = "Dermatologie/Tagesklinik (für teilstationäre Pflegesätze)",
  "3601" = "Intensivmedizin/Schwerpunkt Innere Medizin",
  "3603" = "Intensivmedizin/Schwerpunkt Kardiologie",
  "3610" = "Intensivmedizin/Schwerpunkt Pädiatrie",
  "3617" = "Intensivmedizin/Schwerpunkt Neurochirurgie",
  "3618" = "Intensivmedizin/Schwerpunkt Chirurgie",
  "3621" = "Intensivmedizin/Herzchirurgie",
  "3622" = "Intensivmedizin/Schwerpunkt Urologie",
  "3624" = "Intensivmedizin/Schwerpunkt Frauenheilkunde und Geburtshilfe",
  "3626" = "Intensivmedizin/Schwerpunkt Hals-, Nasen-, Ohrenheilkunde",
  "3628" = "Intensivmedizin/Schwerpunkt Neurologie",
  "3650" = "Operative Intensivmedizin/Schwerpunkt Chirurgie",
  "3651" = "Intensivmedizin/Thorax-Herzchirurgie",
  "3652" = "Intensivmedizin/Herz-Thoraxchirurgie",
  "3750" = "Angiologie",
  "3751" = "Radiologie",
  "3752" = "Palliativmedizin",
  "3753" = "Schmerztherapie",
  "3754" = "Heiltherapeutische Abteilung",
  "3755" = "Wirbelsäulenchirurgie",
  "3756" = "Suchtmedizin",
  "3757" = "Visceralchirurgie",
  "3758" = "Weaningeinheit"
)

# Label-Handling: JSON-Label (falls vorhanden) hat Vorrang, sonst FA_LABELS;
# unbekannte Codes bleiben ohne Label.
fa_label <- function(code, labels = NULL) {
  code <- as.character(code)
  lbl <- NA_character_
  if (!is.null(labels) && code %in% names(labels)) {
    lbl <- unname(labels[code])
  } else if (code %in% names(FA_LABELS)) {
    lbl <- unname(FA_LABELS[code])
  }
  if (is.na(lbl) || !nzchar(lbl)) return(code)
  sprintf("%s (%s)", code, lbl)
}

# ---------------------------------------------------------------------------
# Argumente / Pfade
# ---------------------------------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
json_in <- if (length(args) >= 1) args[1] else file.path("..", "ausgabe", "ergebnis.json")
pdf_out <- if (length(args) >= 2) args[2] else file.path("..", "ausgabe", "bericht.pdf")

if (!file.exists(json_in)) stop("ergebnis.json nicht gefunden: ", json_in)
e <- jsonlite::fromJSON(json_in, simplifyVector = TRUE)

# ---------------------------------------------------------------------------
# Journal-Thema (Fachzeitschriften-Stil, z. B. JAMIA)
# ---------------------------------------------------------------------------
# Gedecktes Grau für die Balken (druck-/graustufenfreundlich) und schlanke
# schwarze Achsen ohne Gitterlinien.
BAR_FILL <- "grey45"

theme_journal <- function(base_size = 10) {
  ggplot2::theme_classic(base_size = base_size) +
    ggplot2::theme(
      axis.line          = element_line(colour = "black", linewidth = 0.3),
      axis.ticks         = element_line(colour = "black", linewidth = 0.3),
      axis.text          = element_text(colour = "black"),
      axis.title         = element_text(colour = "black"),
      panel.grid         = element_blank(),
      panel.background   = element_blank(),
      plot.background    = element_blank(),
      plot.title         = element_text(size = base_size + 1, face = "bold",
                                        hjust = 0, colour = "black")
    )
}

# ---------------------------------------------------------------------------
# Helfer
# ---------------------------------------------------------------------------
# Neue Seite mit Titel
new_page <- function(title) {
  grid::grid.newpage()
  grid::grid.text(title, x = 0.5, y = 0.97, gp = grid::gpar(fontsize = 14, fontface = "bold"))
}

# Benannte Liste (0..n) -> data.frame(Kategorie, Anzahl)
named_df <- function(nv) {
  if (is.null(nv) || length(nv) == 0) return(data.frame())
  n <- names(nv)
  if (is.null(n)) n <- as.character(seq_along(nv))
  data.frame(Kategorie = n, Anzahl = as.numeric(unlist(nv)),
             stringsAsFactors = FALSE)
}

# Natürliche Reihenfolge von (Alters-)Kategorien: aufsteigend nach führender
# Zahl; Kategorien ohne führende Zahl (z. B. "unknown") ans Ende.
age_order <- function(cats) {
  num <- suppressWarnings(as.numeric(sub("^([0-9]+).*$", "\\1", cats)))
  has_num <- !is.na(num)
  c(cats[has_num][order(num[has_num])], cats[!has_num])
}

# Balkendiagramm im Journal-Stil.
#   vertical = TRUE  -> VERTIKALE Balken (Kategorie auf x-Achse) [Standard]
#   vertical = FALSE -> horizontale Balken (coord_flip)
#   order    = "count"    -> nach Häufigkeit absteigend
#              "natural"  -> natürliche Reihenfolge (z. B. Altersklassen),
#                            NICHT nach Häufigkeit
#              Vektor     -> explizite Reihenfolge der Kategorien
bar_plot <- function(df, titel, vertical = TRUE, order = "count",
                     xlab = "Category", ylab = "Frequency") {
  if (nrow(df) == 0) return(NULL)
  df <- aggregate(Anzahl ~ Kategorie, data = df, FUN = sum)

  if (is.character(order)) {
    if (order == "count") {
      df <- df[order(-df$Anzahl), , drop = FALSE]
      ord <- rev(df$Kategorie)
    } else if (order == "natural") {
      ord <- age_order(unique(df$Kategorie))
    } else {
      ord <- order
    }
  } else {
    ord <- order
  }
  df$Kategorie <- factor(df$Kategorie, levels = ord)

  p <- ggplot(df, aes(x = Kategorie, y = Anzahl)) +
    geom_col(fill = BAR_FILL, width = 0.7, colour = "black", linewidth = 0.2) +
    labs(title = titel, x = xlab, y = ylab) +
    theme_journal()

  if (vertical) {
    # Vertikale Balken mit Beschriftung darüber
    p + geom_text(aes(label = Anzahl), vjust = -0.5, size = 3, colour = "black") +
      scale_y_continuous(expand = expansion(mult = c(0, 0.15)))
  } else {
    # Horizontale Balken mit Beschriftung rechts daneben
    p + coord_flip() +
      geom_text(aes(label = Anzahl), hjust = -0.2, size = 3, colour = "black") +
      scale_y_continuous(expand = expansion(mult = c(0, 0.15)))
  }
}

# Histogramm für ganzzahlige Verteilung (Anzahl X je Einheit/Schritt)
hist_plot <- function(nv, titel, xlab, ylab = "Frequency") {
  if (is.null(nv) || length(nv) == 0) return(NULL)
  df <- named_df(nv)
  df$x <- suppressWarnings(as.numeric(df$Kategorie))
  if (any(is.na(df$x))) df$x <- seq_len(nrow(df))
  ggplot(df, aes(x = x, y = Anzahl)) +
    geom_col(fill = BAR_FILL, width = 0.7, colour = "black", linewidth = 0.2) +
    geom_text(aes(label = Anzahl), vjust = -0.5, size = 3, colour = "black") +
    scale_x_continuous(breaks = seq(min(df$x), max(df$x), by = 1)) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.15))) +
    labs(title = titel, x = xlab, y = ylab) +
    theme_journal()
}

# Histogramm der Altersverteilung: Die Daten liegen bereits als Altersklassen
# gebündelt vor (z. B. "0-17", "18-29", ..., "80+", "unbekannt"). Jede Klasse
# wird als Rechteck über ihrem Altersintervall auf einer kontinuierlichen
# x-Achse (Jahre) gezeichnet — echte Histogramm-Darstellung, keine Balken.
# "80+" ist offen -> oben bei `open_upper` abgeschnitten (nur Anzeige).
# "unbekannt" kann nicht auf der Achse platziert werden -> als Caption ausgegeben.
age_hist <- function(nv, titel, xlab = "Age (years)", ylab = "Cases",
                     open_upper = 90) {
  if (is.null(nv) || length(nv) == 0) return(NULL)

  unknown_keys <- c("unbekannt", "unknown", "unbestimmt")
  is_unknown   <- names(nv) %in% unknown_keys
  unknown      <- sum(as.numeric(unlist(nv[is_unknown])), na.rm = TRUE)

  plot_names <- names(nv)[!is_unknown]
  if (length(plot_names) == 0) return(NULL)

  # Bin-Grenzen parsen: "a-b" -> [a, b+1) ; "a+" -> [a, open_upper)
  bins <- t(vapply(plot_names, function(k) {
    if (grepl("^([0-9]+)-([0-9]+)$", k)) {
      m <- regmatches(k, regexec("^([0-9]+)-([0-9]+)$", k))[[1]]
      c(as.numeric(m[2]), as.numeric(m[3]) + 1)
    } else if (grepl("^([0-9]+)\\+$", k)) {
      m <- regmatches(k, regexec("^([0-9]+)\\+$", k))[[1]]
      c(as.numeric(m[2]), open_upper)
    } else {
      c(NA_real_, NA_real_)
    }
  }, numeric(2)))

  df <- data.frame(xmin = bins[, 1], xmax = bins[, 2],
                   Anzahl = as.numeric(unlist(nv[plot_names])))
  df <- df[!is.na(df$xmin), , drop = FALSE]
  if (nrow(df) == 0) return(NULL)

  p <- ggplot(df) +
    geom_rect(aes(xmin = xmin, xmax = xmax, ymin = 0, ymax = Anzahl),
              fill = BAR_FILL, colour = "black", linewidth = 0.2) +
    geom_text(aes(x = (xmin + xmax) / 2, y = Anzahl, label = Anzahl),
              vjust = -0.5, size = 3, colour = "black") +
    scale_x_continuous(breaks = seq(floor(min(df$xmin)), open_upper, by = 10),
                       limits = c(floor(min(df$xmin)), open_upper)) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.15))) +
    labs(title = titel, x = xlab, y = ylab) +
    theme_journal()

  if (unknown > 0) {
    p <- p + labs(caption = sprintf("Unknown age: %d case(s)", unknown))
  }
  p
}

# Zwei Grobs auf einer Seite zeichnen (Titel über grid.arrange)
arrange_plots <- function(grobs, titel, ncol = 2) {
  grobs <- Filter(Negate(is.null), grobs)
  if (length(grobs) == 0) return(invisible(NULL))
  gridExtra::grid.arrange(grobs = grobs, ncol = min(ncol, length(grobs)),
                          top = grid::textGrob(titel, gp = grid::gpar(fontsize = 14, fontface = "bold")))
}

# Ein einzelnes Diagramm auf einer Seite
plot_one <- function(grob, titel) {
  if (is.null(grob)) return(invisible(NULL))
  gridExtra::grid.arrange(grob, top = grid::textGrob(titel, gp = grid::gpar(fontsize = 14, fontface = "bold")))
}

# Minimales Tabellen-Thema im Journal-Stil
table_theme <- function() {
  gridExtra::ttheme_minimal(
    core = list(bg_params = list(fill = c("grey97", "white"))),
    colhead = list(fg_params = list(fontface = "bold"))
  )
}

# ---------------------------------------------------------------------------
# ICD-10-GM — Kapitel der Klassifikation
# ---------------------------------------------------------------------------
# Die 22 Kapitel der ICD-10-GM gemäß https://www.icd-code.de/icd/code/ICD-10-GM.html .
# Die in ergebnis.json gezählten 3-Steller werden auf diese Kapitel aggregiert.
ICD_KAPITEL <- data.frame(
  kapitel = c("I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI",
              "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX",
              "XXI", "XXII"),
  bereich = c("A00-B99", "C00-D48", "D50-D89", "E00-E90", "F00-F99", "G00-G99",
              "H00-H59", "H60-H95", "I00-I99", "J00-J99", "K00-K93", "L00-L99",
              "M00-M99", "N00-N99", "O00-O99", "P00-P96", "Q00-Q99", "R00-R99",
              "S00-T98", "V00-Y99", "Z00-Z99", "U00-U99"),
  titel = c(
    "Bestimmte infektiöse und parasitäre Krankheiten",
    "Neubildungen",
    paste("Krankheiten des Blutes und der blutbildenden Organe sowie bestimmte",
          "Störungen mit Beteiligung des Immunsystems"),
    "Endokrine, Ernährungs- und Stoffwechselkrankheiten",
    "Psychische und Verhaltensstörungen",
    "Krankheiten des Nervensystems",
    "Krankheiten des Auges und der Augenanhangsgebilde",
    "Krankheiten des Ohres und des Warzenfortsatzes",
    "Krankheiten des Kreislaufsystems",
    "Krankheiten des Atmungssystems",
    "Krankheiten des Verdauungssystems",
    "Krankheiten der Haut und der Unterhaut",
    "Krankheiten des Muskel-Skelett-Systems und des Bindegewebes",
    "Krankheiten des Urogenitalsystems",
    "Schwangerschaft, Geburt und Wochenbett",
    paste("Bestimmte Zustände, die ihren Ursprung in der Perinatalperiode haben"),
    "Angeborene Fehlbildungen, Deformitäten und Chromosomenanomalien",
    paste("Symptome und abnorme klinische und Laborbefunde, die anderenorts",
          "nicht klassifiziert sind"),
    paste("Verletzungen, Vergiftungen und bestimmte andere Folgen",
          "äußerer Ursachen"),
    "Äußere Ursachen von Morbidität und Mortalität",
    paste("Faktoren, die den Gesundheitszustand beeinflussen und zur",
          "Inanspruchnahme des Gesundheitswesens führen"),
    "Schlüsselnummern für besondere Zwecke"
  ),
  stringsAsFactors = FALSE
)

# Index des ICD-10-GM-Kapitels (1..22) für einen 3-Steller-Code; NA, falls der
# Code nicht zuzuordnen ist (z. B. unbekanntes Präfix).
icd_kapitel_index <- function(code) {
  letter <- substr(code, 1, 1)
  num <- suppressWarnings(as.numeric(substr(code, 2, 3)))
  if (is.na(num) || !nzchar(letter)) return(NA_integer_)
  switch(letter,
    "A" = 1L, "B" = 1L,
    "C" = 2L, "D" = if (num <= 48) 2L else 3L,
    "E" = 4L, "F" = 5L, "G" = 6L,
    "H" = if (num <= 59) 7L else 8L,
    "I" = 9L, "J" = 10L, "K" = 11L, "L" = 12L, "M" = 13L, "N" = 14L,
    "O" = 15L, "P" = 16L, "Q" = 17L, "R" = 18L, "S" = 19L, "T" = 19L,
    "U" = 22L, "V" = 20L, "W" = 20L, "X" = 20L, "Y" = 20L, "Z" = 21L,
    NA_integer_)
}

wrap_text <- function(s, width = 42) {
  vapply(s, function(x) paste(strwrap(x, width = width), collapse = "\n"), "")
}

# ---------------------------------------------------------------------------
# PDF öffnen
# ---------------------------------------------------------------------------
dir.create(dirname(pdf_out), showWarnings = FALSE, recursive = TRUE)
cairo_pdf(pdf_out, width = 11, height = 8.5, onefile = TRUE)

# ---- Seite 1: Übersicht + Geschlechter + Alter ----------------------------
u <- e$uebersicht
ver <- if (is.null(e$software_version)) "unknown" else e$software_version
ts  <- if (is.null(e$zeitstempel)) "unknown" else e$zeitstempel
overview <- data.frame(
  `Indicator`        = c("DocumentReferences (documents)",
                         "Patients with ≥ 1 document",
                         "Cases (institution contacts)",
                         "Analysis software",
                         "Analysis timestamp"),
  `Value`            = c(u$anzahl_dokumente, u$anzahl_patienten, u$anzahl_faelle,
                         paste0("GeMTeX-Kohorte v", ver), ts),
  check.names         = FALSE
)
new_page("GeMTeX – Cohort Analysis (FHIR R4 / MII)")
gridExtra::grid.table(overview, rows = NULL, theme = table_theme())

# Geschlechter (Englisch)
df_g <- named_df(e$geschlechter)
if (nrow(df_g) > 0) {
  lu <- c(male = "Male", female = "Female", unknown = "Unknown",
          other = "Other", weiblich = "Female", männlich = "Male", unbekannt = "Unknown")
  df_g$Kategorie <- ifelse(df_g$Kategorie %in% names(lu),
                           unname(lu[df_g$Kategorie]), df_g$Kategorie)
  df_g <- aggregate(Anzahl ~ Kategorie, data = df_g, FUN = sum)
  plot_one(bar_plot(df_g, "Sex distribution (per case)",
                    xlab = "Sex", ylab = "Cases"),
           "Sex distribution (per case)")
}

# Alter — Histogramm der Altersklassen (kontinuierliche x-Achse in Jahren)
df_a <- named_df(e$alter)
if (nrow(df_a) > 0) {
  nv_a <- setNames(as.list(df_a$Anzahl), df_a$Kategorie)
  plot_one(age_hist(nv_a, "Age distribution (per case)",
                    xlab = "Age (years)", ylab = "Cases"),
           "Age distribution (per case)")
}

# ---- Fachabteilungen ------------------------------------------------------
# Anzeige mit Codelabel (Klammerausdruck), z. B. "2700 (Augenheilkunde)".
fa <- e$fachabteilungen
if (length(fa$top10) > 0) {
  fa_labels <- NULL
  if (is.data.frame(fa$top10)) {
    codes_t10 <- as.character(fa$top10$code)
    anz_t10   <- as.numeric(fa$top10$anzahl)
    if ("label" %in% names(fa$top10)) {
      fa_labels <- setNames(as.character(fa$top10$label), codes_t10)
    }
  } else {
    codes_t10 <- vapply(fa$top10, function(x) x$code, "")
    anz_t10   <- vapply(fa$top10, function(x) as.numeric(x$anzahl), 0)
  }
  platzhalter <- c("Other departments", "No information")
  kategorien  <- vapply(c(codes_t10, platzhalter), function(k) {
    if (k %in% platzhalter) k else fa_label(k, fa_labels)
  }, "")
  df_fa <- data.frame(
    Kategorie = kategorien,
    Anzahl    = c(anz_t10, fa$uebrige, fa$keine_angabe),
    stringsAsFactors = FALSE
  )
  # Horizontale Balken wegen der langen Labels
  plot_one(bar_plot(df_fa, "Departments", vertical = FALSE,
                    xlab = "Department code (label)", ylab = "Cases"),
           "Departments (Top 10 + Other + No information)")
}

# ---- Histogramme: Fälle/Patient, Docs/Fall --------------------------------
arrange_plots(list(
  hist_plot(e$faelle_pro_patient, "Number of cases per patient", "Cases per patient"),
  hist_plot(e$docs_pro_fall, "Number of DocumentReferences per case", "Documents per case")
), "Cases per patient  &  Documents per case")

# ---- Liegezeit (VERTIKALE Balken) + ICD ------------------------------------
df_lz <- named_df(e$liegezeit)
if (nrow(df_lz) > 0) {
  df_lz$Kategorie <- vapply(df_lz$Kategorie, function(k) {
    if (grepl("Liegezeit", k)) "Not determinable"
    else {
      d <- suppressWarnings(as.numeric(sub("^([0-9]+).*$", "\\1", k)))
      if (!is.na(d)) paste0(d, " day", ifelse(d == 1, "", "s")) else k
    }
  }, "")
  plot_one(bar_plot(df_lz, "Length of stay", vertical = TRUE, order = "natural",
                    xlab = "Length of stay", ylab = "Cases"),
           "Length of stay (days)")
}

df_icd <- named_df(e$icd)
if (nrow(df_icd) > 0) {
  # ICD-10-GM 3-Steller auf die 22 Kapitel aggregieren
  idx <- vapply(df_icd$Kategorie, icd_kapitel_index, integer(1))
  ok  <- !is.na(idx)
  n_zugeordnet <- sum(df_icd$Anzahl[ok])
  n_offen      <- sum(df_icd$Anzahl[!ok])

  kap <- ICD_KAPITEL
  kap$Anzahl <- 0
  if (any(ok)) {
    agg <- aggregate(Anzahl ~ idx, data = data.frame(
      idx = idx[ok], Anzahl = df_icd$Anzahl[ok]), FUN = sum)
    kap$Anzahl[agg$idx] <- agg$Anzahl
  }
  kap <- kap[kap$Anzahl > 0, , drop = FALSE]
  kap <- kap[order(-kap$Anzahl), , drop = FALSE]
  kap$Label <- sprintf("%s · %s\n(%s)", kap$kapitel, wrap_text(kap$titel), kap$bereich)

  # Kapitel-Balkendiagramm (horizontal, sortiert nach Häufigkeit)
  p_icd <- ggplot(kap, aes(x = Label, y = Anzahl)) +
    geom_col(fill = BAR_FILL, width = 0.7, colour = "black", linewidth = 0.2) +
    coord_flip() +
    geom_text(aes(label = Anzahl), hjust = -0.2, size = 3, colour = "black") +
    scale_y_continuous(expand = expansion(mult = c(0, 0.15))) +
    labs(title = "ICD-10-GM chapters (aggregated from 3-character codes)",
         x = NULL, y = "Count") +
    theme_journal()
  plot_one(p_icd, sprintf("ICD-10-GM chapters (3-character codes, %d instances%s)",
                          n_zugeordnet,
                          ifelse(n_offen > 0, sprintf(", %d unmapped", n_offen), "")))

  # Kapitel-Tabelle mit Anteilen
  tab <- data.frame(
    Chapter   = kap$kapitel,
    Range     = kap$bereich,
    Title     = kap$titel,
    Count     = kap$Anzahl,
    Share     = sprintf("%.1f%%", 100 * kap$Anzahl / max(sum(kap$Anzahl), 1)),
    stringsAsFactors = FALSE, check.names = FALSE
  )
  tt <- table_theme()
  tt$core$fg_params$fontsize  <- 8
  tt$colhead$fg_params$fontsize <- 9
  gridExtra::grid.arrange(
    gridExtra::tableGrob(tab, rows = NULL, theme = tt),
    top = grid::textGrob("ICD-10-GM chapters — table",
                         gp = grid::gpar(fontsize = 14, fontface = "bold")))
}

# ---- DocumentReference.type (KDL / XDS) -----------------------------------
dt <- e$documentreference_type
arrange_plots(list(
  bar_plot(named_df(dt$kdl), "KDL system", xlab = "KDL code", ylab = "Count"),
  bar_plot(named_df(dt$xds), "XDS system", xlab = "XDS code", ylab = "Count")
), sprintf("DocumentReference.type – KDL / XDS\n(type not defined: %d)", dt$nicht_definiert))

# ---- DocumentReference.category (XDS) -------------------------------------
# Seite immer zeigen — auch ohne gefundene Codes (Hinweis statt leerer Seite).
dc <- e$documentreference_category
if (is.null(dc)) dc <- list(xds = NULL, nicht_definiert = NULL)
cat_title <- sprintf("DocumentReference.category – XDS classCode\n(category without coding: %d, coding without expected classCode system: %d)",
                     ifelse(is.null(dc$nicht_definiert), 0, dc$nicht_definiert),
                     ifelse(is.null(dc$ohne_erwartetes_system), 0, dc$ohne_erwartetes_system))
p_cat <- bar_plot(named_df(dc$xds), "XDS system", xlab = "XDS category code", ylab = "Count")
if (is.null(p_cat)) {
  new_page(cat_title)
  grid::grid.text("No category codes found (empty XDS classCode data)",
                  x = 0.5, y = 0.5, gp = grid::gpar(fontsize = 12, colour = "grey30"))
} else {
  plot_one(p_cat, cat_title)
}

# ---- DocumentReference NLP-Verarbeitungsstatus (MII-Extension) -------------
nlps <- e$nlp_processing_status
if (!is.null(nlps)) {
  plot_one(bar_plot(named_df(nlps$codes), "NLP processing status code",
                    xlab = "Code", ylab = "Documents"),
           sprintf("NLP processing status (extension)\n(not present / no valid codes: %d)",
                   nlps$nicht_definiert))
}

# ---- Verknüpfungs-Check (Zusammenfassung) ---------------------------------
new_page("Link check (broken-reference check)")
vk_sum <- e$verknuepfungscheck_zusammenfassung
if (is.data.frame(vk_sum) && nrow(vk_sum) > 0) {
  # Neue strukturierte Zusammenfassung: alle erwarteten Kanten, auch 0-Zählungen
  agg2 <- data.frame(Edge = vk_sum$kante, OK = vk_sum$ok, Broken = vk_sum$broken,
                     stringsAsFactors = FALSE)
  gridExtra::grid.table(agg2, rows = NULL, theme = table_theme())
} else {
  # Fallback für ältere ergebnis.json ohne Zusammenfassung: aus Rohdaten aggregieren
  vk <- e$verknuepfungscheck
  if (is.data.frame(vk) && nrow(vk) > 0) {
    vk$ok <- as.logical(vk$aufloesbar) & as.logical(vk$typ_ok)
    agg <- aggregate(vk$ok, by = list(Edge = vk$kante), FUN = function(x) c(OK = sum(x), Broken = sum(!x)))
    agg2 <- do.call(rbind, lapply(seq_len(nrow(agg)), function(i) {
      data.frame(Edge = agg$Edge[i], OK = agg$x[i][1], Broken = agg$x[i][2])
    }))
    gridExtra::grid.table(agg2, rows = NULL, theme = table_theme())
  } else {
    grid::grid.text("No reference checks performed", y = 0.5)
  }
}

# ---- Profil-Check (Zusammenfassung) ---------------------------------------
pc <- e$profilcheck
new_page("DocumentReference profile check (lightweight)")
if (is.data.frame(pc) && nrow(pc) > 0) {
  s <- data.frame(
    Criterion = c("Profile referenced", "Status present", "Type present",
                  "Subject present", "Content/Attachment", "Context.Encounter",
                  "Fully conformant"),
    Count = c(sum(pc$profil), sum(pc$status), sum(pc$type),
              sum(pc$subject), sum(pc$content), sum(pc$context_encounter),
              sum(pc$gesamt)),
    stringsAsFactors = FALSE
  )
  s$`Proportion (%)` <- round(100 * s$Count / nrow(pc), 1)
  gridExtra::grid.table(s, rows = NULL, theme = table_theme())
} else {
  grid::grid.text("No documents available", y = 0.5)
}

dev.off()
cat("PDF-Bericht erzeugt:", pdf_out, "\n")
