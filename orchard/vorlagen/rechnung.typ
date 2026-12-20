// Rechnung, Angebot, Stornorechnung und Wartungsbericht. Alle Texte kommen fertig als Daten aus
// daten.json und werden nur als Text gesetzt, nie als Typst-Quelltext.
#let d = json(sys.inputs.daten)
#let grau = luma(38%)
#let linie = 0.5pt + luma(72%)
#let zeilen(s) = s.split("\n").map(z => [#z]).join(linebreak())
#let klein(i) = text(size: 8pt, fill: grau, i)

#set document(title: d.titel + " " + d.nummer, author: d.absender.name)
#set text(font: ("Inter", "Noto Sans", "Liberation Sans", "DejaVu Sans"), size: 9.5pt, lang: "de", hyphenate: false)
#set par(leading: 0.62em, spacing: 1em)
#set page(
  paper: "a4",
  margin: (left: 25mm, right: 20mm, top: 20mm, bottom: 36mm),
  background: if d.entwurf { rotate(-35deg, text(size: 90pt, weight: "bold", fill: luma(93%))[Entwurf]) } else if d.kopie { rotate(-35deg, text(size: 90pt, weight: "bold", fill: luma(93%))[Kopie]) },
  footer-descent: 8mm,
  footer: {
    set text(size: 7.5pt, fill: grau)
    set par(leading: 0.5em)
    line(length: 100%, stroke: linie)
    v(1mm)
    grid(
      columns: (1fr, 1.15fr, 1.25fr, auto),
      column-gutter: 5mm,
      ..d.fuss.map(s => s.map(z => [#z]).join(linebreak())),
      align(right, context if counter(page).final().first() > 1 [#d.nummer #linebreak() Seite #counter(page).display() von #counter(page).final().first()]),
    )
  },
)

// Anschriftfeld passend für Fensterumschläge (DIN 5008)
#grid(
  columns: (85mm, 1fr),
  column-gutter: 8mm,
  block(height: 62mm, width: 85mm, {
    v(22mm)
    text(size: 7pt, fill: grau, d.absender.zeile)
    v(1.5mm)
    set text(size: 10.5pt)
    d.an.map(z => [#z]).join(linebreak())
  }),
  align(right, {
    text(size: 13pt, weight: "semibold", d.absender.name)
    v(19mm)
    set text(size: 9pt)
    set par(justify: false)
    grid(
      columns: (auto, auto),
      column-gutter: 4mm,
      row-gutter: 2.2mm,
      align: (left, right),
      ..d.info.map(((k, w)) => (text(fill: grau, k), if w.len() < 36 { box(w) } else [#w])).flatten(),
    )
  }),
)

#v(6mm)
#text(size: 17pt, weight: "semibold")[#d.titel#if d.nummer != "" [ #d.nummer]]
#if d.betreff != "" {
  v(-2mm)
  text(size: 11pt, fill: grau, d.betreff)
}
#v(4mm)

#if d.art == "bericht" {
  table(
    columns: (1fr, auto, auto),
    stroke: none,
    inset: (x: 0mm, y: 2.4mm),
    column-gutter: 6mm,
    align: (left, left, right),
    table.header(klein[Schritt], klein[Ergebnis], klein[Dauer], table.hline(stroke: linie)),
    ..d.schritte.map(z => (..z.map(w => [#w]), table.hline(stroke: 0.3pt + luma(85%)))).flatten(),
  )
  v(2mm)
  text(weight: "semibold", d.ergebnis)
  if d.lage.len() > 0 {
    v(6mm)
    text(size: 11pt, weight: "semibold")[Zustand]
    v(1mm)
    grid(columns: (auto, auto), column-gutter: 10mm, row-gutter: 2.6mm, ..d.lage.map(((k, w)) => (text(fill: grau, k), [#w])).flatten())
  }
  if d.schluss != "" {
    v(6mm)
    zeilen(d.schluss)
  }
} else {
  if d.einleitung != "" {
    zeilen(d.einleitung)
    v(3mm)
  }
  set text(number-width: "tabular")
  let satz = d.steuerspalte
  table(
    columns: if satz { (auto, 1fr, auto, auto, auto, auto) } else { (auto, 1fr, auto, auto, auto) },
    stroke: none,
    inset: (x: 0mm, y: 2.4mm),
    column-gutter: 5mm,
    align: (i, _) => if i < 2 { left } else { right },
    table.header(
      klein[Pos.], klein[Beschreibung], klein[Menge], klein[Einzelpreis],
      ..if satz { (klein[USt.],) }, klein[Betrag],
      table.hline(stroke: linie),
    ),
    ..d.positionen.enumerate().map(((i, p)) => (
      text(fill: grau, str(i + 1)), zeilen(p.text), [#p.menge], [#p.preis],
      ..if satz { ([#p.satz],) }, [#p.netto],
      table.hline(stroke: 0.3pt + luma(85%)),
    )).flatten(),
  )
  v(1mm)
  block(breakable: false, width: 100%, {
    align(right, block(width: 88mm, {
      grid(
        columns: (1fr, auto),
        column-gutter: 4mm,
        row-gutter: 2.6mm,
        align: (left, right),
        ..d.summe.map(((k, w)) => (text(fill: grau, k), [#w])).flatten(),
      )
      if d.summe.len() > 0 { line(length: 100%, stroke: linie) }
      grid(
        columns: (1fr, auto),
        align: (left, right),
        ..d.gesamt.map(w => text(size: 11.5pt, weight: "semibold", w)),
      )
    }))
    v(6mm)
    d.hinweise.map(h => zeilen(h)).join(parbreak())
  })
  if d.schluss != "" {
    v(2mm)
    zeilen(d.schluss)
  }
}
