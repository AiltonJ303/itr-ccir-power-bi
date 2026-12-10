// =============================================================================
// FATO_FISCALIZACAO  ·  tax audits (1 row per audit notice)
// -----------------------------------------------------------------------------
// EN: Built to survive a spreadsheet that people edit by hand:
//     - Takes the FIRST sheet whose name contains "FISCALIZ" (no exact name).
//     - Finds each column by a naming RULE (Regras), so typos, extra columns
//       and a different column order do not break the refresh. If no column
//       has "PAGO" in its name, VR PAGO = the column right before COF.
//     - "?" and blanks become null; rows with nothing besides the year go.
//     - FARM NAMES: removes the "FAZENDA " prefix and unifies spellings of the
//       same farm (accent-insensitive, Levenshtein distance up to 1, or up to 2
//       for names with 12+ letters, minimum 5 letters), but NEVER when the
//       final numeral differs ("SANTA LUZIA I" x "SANTA LUZIA II"). The most
//       frequent spelling wins.
// PT: Colunas achadas por regra de nome e unificação de nomes de fazenda
//     parecidos (distância de Levenshtein).
//
// Analogy: Levenshtein distance counts how many keystrokes separate two words.
// "RIBEIRAO FUNDO" and "RIBEIRÃO FUNDO" are one keystroke apart (the accent),
// so they are treated as the same farm. "SANTA LUZIA I" and "SANTA LUZIA II"
// are also one keystroke apart, but they are different farms, so the numeral
// rule blocks the match.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), null, true),

    AbaFiscalizacao = Table.SelectRows(
        Fonte,
        each [Kind] = "Sheet" and Text.Contains(Text.Upper(Text.From([Item])), "FISCALIZ")
    ),
    Dados = AbaFiscalizacao{0}[Data],

    Norm = (n as any) as text =>
        if n = null then "" else Text.Upper(Text.Trim(Text.Clean(Text.From(n)))),

    // output column  |  rule that recognizes it in the sheet header
    Regras = {
        {"ANO", (n) => n = "ANO"},
        {"FAZENDA", (n) => n = "FAZENDA" or Text.StartsWith(n, "FAZENDA")},
        {"ESTADO", (n) => n = "ESTADO" or n = "UF"},
        {"EMPRESA PAGADORA", (n) => Text.Contains(n, "EMPRESA")},
        {"TERMO INTIMAÇÃO FISCAL", (n) =>
            Text.Contains(n, "INTIMA") and Text.Contains(n, "FISCAL") and not Text.Contains(n, "CONSTAT")},
        {"TERMO CONSTATAÇÃO E INTIMAÇÃO", (n) => Text.Contains(n, "CONSTAT")},
        {"NOTIFICAÇÃO DE LANÇAMENTO", (n) => Text.Contains(n, "NOTIFIC")},
        {"VR PAGO", (n) => Text.Contains(n, "PAGO")},
        {"COF", (n) => n = "COF" or Text.StartsWith(n, "COF")}
    },

    NomesFinais = List.Transform(Regras, each _{0}),
    ColunasValor = {"VR PAGO"},
    ColunasTexto = List.RemoveItems(NomesFinais, ColunasValor & {"ANO"}),

    ParaValor = (v as any) as nullable number =>
        if v = null then null
        else if v is number then v
        else
            let t = Text.Remove(Text.From(v), {"R", "$", " ", "#(00A0)"})
            in if t = "" or t = "?" then null
               else try Number.FromText(t, "pt-BR") otherwise null,

    ParaAno = (v as any) as nullable number =>
        if v = null then null else try Number.From(v) otherwise null,

    LimparTexto = (v as any) as nullable text =>
        if v = null then null
        else
            let t = Text.Trim(Text.From(v))
            in if t = "" or t = "?" then null else t,

    Promovida = Table.PromoteHeaders(Dados, [PromoteAllScalars = true]),
    Nomes = List.Transform(Table.ColumnNames(Promovida), Norm),
    Colunas = Table.ToColumns(Promovida),
    NLinhas = Table.RowCount(Promovida),

    // position of the first header that passes a rule (-1 if none)
    Posicao = (teste as function) as number =>
        let L = List.Select(List.Positions(Nomes), each teste(Nomes{_}))
        in if List.Count(L) = 0 then -1 else L{0},

    PosCOF = Posicao((n) => n = "COF" or Text.StartsWith(n, "COF")),

    ListasFinais = List.Transform(
        Regras,
        each
            let
                nome = _{0},
                p0 = Posicao(_{1}),
                p =
                    if p0 >= 0 then p0
                    else if nome = "VR PAGO" and PosCOF > 0 then PosCOF - 1
                    else -1
            in
                if p < 0 then List.Repeat({null}, NLinhas) else Colunas{p}
    ),

    Selecionadas = Table.FromColumns(ListasFinais, NomesFinais),

    Limpa = Table.TransformColumns(
        Selecionadas,
        List.Transform(ColunasTexto, (c) => {c, LimparTexto, type nullable text})
            & List.Transform(ColunasValor, (c) => {c, ParaValor, type nullable number})
            & {{"ANO", ParaAno, type nullable number}}
    ),

    // drops rows with no data besides the year
    Validas = Table.SelectRows(
        Limpa,
        each List.NonNullCount(Record.FieldValues(Record.RemoveFields(_, "ANO"))) > 0
    ),

    // ---------- farm name standardization ----------
    LimparFazenda = (t as nullable text) as nullable text =>
        if t = null then null
        else
            let
                u = Text.Combine(
                    List.Select(Text.Split(Text.Upper(Text.Trim(Text.Clean(t))), " "), each _ <> ""),
                    " "),
                v = if Text.StartsWith(u, "FAZENDA ") then Text.AfterDelimiter(u, " ") else u
            in v,

    SemAcento = (t as text) as text =>
        List.Accumulate(
            {{"Á","A"},{"À","A"},{"Â","A"},{"Ã","A"},{"É","E"},{"Ê","E"},
             {"Í","I"},{"Ó","O"},{"Ô","O"},{"Õ","O"},{"Ú","U"},{"Ç","C"}},
            t,
            (s, p) => Text.Replace(s, p{0}, p{1})
        ),

    // Levenshtein distance (edit distance) between two texts
    Lev = (a as text, b as text) as number =>
        let
            A = Text.ToList(a),
            B = Text.ToList(b),
            Ini = {0 .. List.Count(B)},
            Final = List.Accumulate(
                List.Positions(A),
                Ini,
                (prev, i) =>
                    List.Accumulate(
                        List.Positions(B),
                        {i + 1},
                        (cur, j) =>
                            cur & {List.Min({
                                prev{j + 1} + 1,
                                cur{j} + 1,
                                prev{j} + (if A{i} = B{j} then 0 else 1)
                            })}
                    )
            )
        in
            List.Last(Final),

    // true when the last word is a numeral and it differs (I x II, 1 x 2)
    NumeralDiferente = (a as text, b as text) as logical =>
        let
            ua = List.Last(Text.Split(a, " ")),
            ub = List.Last(Text.Split(b, " ")),
            Num = (x as text) as logical =>
                List.Contains({"I","II","III","IV","V","VI","VII","VIII","IX","X"}, x)
                or Text.Select(x, {"0".."9"}) <> ""
        in
            ua <> ub and (Num(ua) or Num(ub)),

    Parecidos = (a as text, b as text) as logical =>
        a = b
        or (
            not NumeralDiferente(a, b)
            and List.Min({Text.Length(a), Text.Length(b)}) >= 5
            and Lev(a, b) <= (if List.Min({Text.Length(a), Text.Length(b)}) >= 12 then 2 else 1)
        ),

    ComFazendaLimpa = Table.TransformColumns(
        Validas,
        {{"FAZENDA", LimparFazenda, type nullable text}}
    ),

    // most frequent spelling first: it becomes the "canonical" name
    Contagem = Table.Sort(
        Table.Group(
            Table.SelectRows(ComFazendaLimpa, each [FAZENDA] <> null),
            {"FAZENDA"},
            {{"N", each Table.RowCount(_), Int64.Type}}
        ),
        {{"N", Order.Descending}, {"FAZENDA", Order.Ascending}}
    ),
    NomesDistintos = Contagem[FAZENDA],

    Canonicos = List.Accumulate(
        NomesDistintos,
        {},
        (acc, nome) =>
            if List.AnyTrue(List.Transform(acc, each Parecidos(SemAcento(nome), SemAcento(_))))
            then acc
            else acc & {nome}
    ),

    ListaCanon = List.Transform(
        NomesDistintos,
        (nome) =>
            List.First(
                List.Select(Canonicos, each Parecidos(SemAcento(nome), SemAcento(_))),
                nome
            )
    ),

    Mapa = Record.FromList(ListaCanon, NomesDistintos),

    FazendaPadronizada = Table.TransformColumns(
        ComFazendaLimpa,
        {{"FAZENDA",
          each if _ = null then null else Record.FieldOrDefault(Mapa, _, _),
          type nullable text}}
    ),

    Ordenada = Table.ReorderColumns(FazendaPadronizada, NomesFinais),

    Resultado = Table.TransformColumnTypes(
        Ordenada,
        {{"VR PAGO", Currency.Type}, {"ANO", Int64.Type}}
    )
in
    Resultado
