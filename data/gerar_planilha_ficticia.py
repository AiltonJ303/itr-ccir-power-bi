"""
Gera IMPOSTOS_FICTICIO.xlsx: mesma estrutura de abas, colunas e tabelas da
planilha real (IMPOSTOS_OFICIAL.xlsx), mas com dados 100% inventados.

As "sujeiras" da base real são reproduzidas DE PROPÓSITO (NIRF "-", valores
em texto "R$ 45,30", espaço não separável, "APROVADO", número de chamado
digitado no lugar do valor, nomes de fazenda com erro de digitação...),
porque são elas que justificam cada passo do ETL.
"""
import random
import sys

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.worksheet.table import Table, TableStyleInfo

random.seed(42)
OUT = sys.argv[1]

FONT = Font(name="Arial", size=10)
HEAD = Font(name="Arial", size=10, bold=True, color="FFFFFF")
FILL = PatternFill("solid", fgColor="1F6F43")

# ------------------------------------------------------------------ cadastros
EMPRESAS = [  # (nome, CNPJ fictício, natureza jurídica)
    ("AGRO HORIZONTE", "00.101.202/0001-10", "SOCIEDADE EMPRESÁRIA LTDA"),
    ("TERRA VIVA AGROPECUÁRIA", "00.303.404/0001-20", "SOCIEDADE ANÔNIMA FECHADA"),
    ("RIO CLARO FLORESTAL", "00.505.606/0001-30", "SOCIEDADE EMPRESÁRIA LTDA"),
    ("SERRA AZUL PARTICIPAÇÕES", "00.707.808/0001-40", "SOCIEDADE ANÔNIMA FECHADA"),
    ("CAMPO BELO AGRÍCOLA", "00.909.010/0001-50", "SOCIEDADE EMPRESÁRIA LTDA"),
]
CIDADES = [  # municípios inventados
    ("SÃO JOSÉ DO VALE", "GO"), ("SERRA DOURADA DO NORTE", "GO"),
    ("LAGOA SERENA", "GO"), ("VALE DO SOSSEGO", "MG"),
    ("PEDRA BRANCA DE MINAS", "MG"), ("BOA ESPERANÇA DO CERRADO", "MG"),
    ("RIO DAS PEDRAS ALTAS", "BA"), ("PALMEIRAS DO TOCANTINS", "TO"),
]
NOMES_FAZENDA = [
    "BOA VISTA", "SANTA LUZIA I", "SANTA LUZIA II", "ÁGUA LIMPA", "PONTE ALTA",
    "SÃO PEDRO", "CAPÃO GRANDE", "LAGOA DOURADA", "RIBEIRÃO FUNDO", "MORRO ALTO",
    "BOM RETIRO", "TRÊS IRMÃOS", "CACHOEIRINHA", "SERRA VERDE", "CÓRREGO RICO",
    "PAU D'ÁLHO", "VEREDA BONITA", "SÃO MATEUS", "BARREIRO", "CAMPO ALEGRE",
    "SANTA HELENA", "PALMITAL", "RETIRO DO MEIO", "BOA SORTE", "SÃO FIDÉLIS",
    "JATOBÁ", "SUCUPIRA", "ESTIVA", "PEDRA PRETA", "BURITI ALTO",
    "SANTA RITA", "CAMPESTRE", "MANGUEIRA", "TABOCA", "SÃO DOMINGOS",
    "LARANJEIRAS", "BELA VISTA", "PORTEIRINHA", "JACARANDÁ", "GAMELEIRA",
    "ARAÇÁ", "MORRO REDONDO", "SANTO ANTÔNIO", "VARGEM GRANDE", "OLHOS D'ÁGUA",
    "QUILOMBO", "CANA BRAVA", "SÃO BENTO", "RECREIO", "TAPERA",
    "MATA DO CEDRO", "SALTO", "PRATA", "CAPIVARA", "SERTÃOZINHO",
    "LAGOINHA", "MIMOSO", "SÃO LOURENÇO", "BREJO SECO", "INDAIÁ",
]
RESPONSAVEIS = ["ANA - BRUNO", "CARLA - DIEGO", "EDUARDO - FERNANDA"]
ANOS_ITR = list(range(2016, 2027))
ANOS_CCIR = list(range(2020, 2027))


def nirf():
    d = [random.randint(0, 9) for _ in range(8)]
    return f"{d[0]}.{d[1]}{d[2]}{d[3]}.{d[4]}{d[5]}{d[6]}-{d[7]}"


def codigo_rural():
    g = lambda n: "".join(str(random.randint(0, 9)) for _ in range(n))
    return f"9{g(2)}.{g(3)}.{g(3)}.{g(3)}-{g(1)}"


# ----------------------------------------------------------- imóveis (base)
imoveis = []
for i, nome in enumerate(NOMES_FAZENDA):
    cidade, uf = random.choice(CIDADES)
    prop = random.choice(EMPRESAS)
    pag = prop if random.random() < 0.7 else random.choice(EMPRESAS)
    cad = prop if random.random() < 0.8 else random.choice(EMPRESAS)
    area = round(random.uniform(80, 4500), 4)
    base = round(area * random.uniform(0.4, 2.2), 2)
    inicio = random.choice([2016] * 6 + [2018, 2020, 2022])
    imoveis.append(dict(
        id=i, nome=f"FAZENDA {nome}", prop=prop, pag=pag, cad=cad,
        estab=random.choice([101, 205, 330, 412]), matricula=random.randint(800, 19999),
        nirf=nirf(), cidade=cidade, uf=uf, area=area, base=base, inicio=inicio,
        codigo=codigo_rural(),
    ))

# 4 imóveis sem NIRF ("-"): o motivo da chave substituta ID_IMOVEL_ITR
for i in (7, 21, 38, 52):
    imoveis[i]["nirf"] = "-"

# 10 NIRFs fixos que o ETL marca como CONSIDERAR ITR = "NÃO"
# (os mesmos que estão no código M de DIM_IMOVEL_ITR)
NIRFS_FORA = {
    3: "1.111.111-1", 9: "1.111.112-2", 15: "1.111.113-3",          # terceiros
    26: "2.222.221-1", 31: "2.222.222-2",                             # vendidos
    40: "3.333.331-1", 44: "3.333.332-2", 47: "3.333.333-3",          # urbano /
    55: "3.333.334-4", 58: "3.333.335-5",                             # descaracterizado
}
for i, n in NIRFS_FORA.items():
    imoveis[i]["nirf"] = n

# 1 imóvel IRREGULAR (sem cadastro): nunca terá valor; o aviso o ignora
IRREGULAR = 59

# ======================================================================= ITR
wb = Workbook()
ws = wb.active
ws.title = "BASE_ITR_OFICIAL"
cab_itr = (["PROPRIETÁRIO REAL", "PAGADORA", "ESTAB", "MATRÍCULA", "SITUAÇÃO", "NIRF",
            "IMÓVEL", "CIDADE", "UF", "ÁREA CADASTRADA", "EMPRESA CADASTRADA", "CNPJ CADASTRO"]
           + [f"VALOR {a}" for a in range(2016, 2025)]
           + ["VALOR 2025", "CHAMADO 2025", "VALOR 2026", "CHAMADO 2026",
              "OBSERVAÇÕES", "RESPONSÁVEL PELAS INFORMAÇÕES", "AÇÃO"])
ws.append(cab_itr)
n_itr = len(imoveis)
col_letra = lambda c: ws.cell(1, c).column_letter
# linha de totais logo abaixo do cabeçalho (o ETL remove "VALORES TOTAIS")
totais = ["VALORES TOTAIS"] + ["-"] * 8 + [None, None, None]
for c in range(13, 13 + 11 + 2):
    nome_col = cab_itr[c - 1]
    if nome_col.startswith("VALOR"):
        L = col_letra(c)
        totais.append(f"=SUM({L}3:{L}{n_itr + 2})")
    else:
        totais.append(None)
ws.append(totais)

valor_2025 = {}
for im in imoveis:
    linha = [im["prop"][0], im["pag"][0], im["estab"], im["matricula"],
             "IRREGULAR" if im["id"] == IRREGULAR else "REGULAR",
             im["nirf"], im["nome"],
             "SJV" if (im["cidade"] == "SÃO JOSÉ DO VALE" and im["id"] % 2 == 0) else im["cidade"],
             im["uf"], im["area"], im["cad"][0], im["cad"][1]]
    v = im["base"]
    anos = {}
    for a in ANOS_ITR:
        if im["id"] == IRREGULAR or a < im["inicio"]:
            anos[a] = None
            continue
        if a in (2019, 2023):
            v = round(v * random.uniform(1.0, 1.15), 2)
        anos[a] = v
    # sujeiras: "-" no lugar de vazio, zero contábil
    if im["id"] % 11 == 5:
        anos[2017] = "-"
    if im["id"] % 13 == 4:
        anos[2018] = 0
    # 2026: alguns ainda pendentes (vazios) para o aviso do Power Automate mostrar
    if im["id"] % 6 == 1:
        anos[2026] = None
    valor_2025[im["nome"]] = anos[2025]
    ch25 = f"CH-{random.randint(100000, 999999)}" if anos[2025] and random.random() < 0.8 else None
    ch26 = f"CH-{random.randint(100000, 999999)}" if (anos[2026] and random.random() < 0.6) or (anos[2026] is None and random.random() < 0.3) else None
    linha += [anos[a] for a in range(2016, 2025)] + [anos[2025], ch25, anos[2026], ch26]
    obs = None
    if im["id"] == IRREGULAR:
        obs = "IMÓVEL SEM CADASTRO NA RECEITA (EXEMPLO FICTÍCIO)"
    elif im["nirf"] == "-":
        obs = "NIRF NÃO INFORMADO"
    linha += [obs, random.choice(RESPONSAVEIS), "CRIAR" if im["id"] == IRREGULAR else None]
    ws.append(linha)

ultima_itr = ws.max_row
ws.add_table(Table(displayName="tbl_ITR", ref=f"A1:{col_letra(len(cab_itr))}{ultima_itr}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleMedium7", showRowStripes=True)))

# ====================================================================== CCIR
wc = wb.create_sheet("BASE_CCIR_OFICIAL")
cab_ccir = (["PROPRIETÁRIA REAL", "EMPRESA PAGADORA", "ESTAB", "IMÓVEL", "ÁREA (HA)", "MATRÍCULA",
             "CÓDIGO DO IMÓVEL RURAL", "MUNICÍPIO", "UF", "EMPRESA CADASTRADA", "CNPJ CADASTRO",
             "NATUREZA JURÍDICA"] + [f"VALOR {a}" for a in ANOS_CCIR]
            + ["CHAMADO 2026", "OBSERVAÇÕES", "AÇÃO"])
wc.append(cab_ccir)
for im in imoveis:
    sem_codigo = im["id"] in (2, 19, 33) or im["id"] == IRREGULAR
    linha = [im["prop"][0], im["pag"][0], im["estab"], im["nome"],
             # área às vezes como texto pt-BR
             f"{im['area']:.4f}".replace(".", ",") if im["id"] % 9 == 0 else im["area"],
             im["matricula"], "-" if sem_codigo else im["codigo"],
             "SJV" if im["cidade"] == "SÃO JOSÉ DO VALE" and im["id"] % 3 == 0 else im["cidade"],
             im["uf"], "-" if im["id"] == IRREGULAR else im["cad"][0],
             "-" if im["id"] == IRREGULAR else im["cad"][1],
             "-" if im["id"] == IRREGULAR else im["cad"][2]]
    v = round(random.uniform(25, 260), 2)
    vals = []
    for a in ANOS_CCIR:
        if im["id"] == IRREGULAR:
            vals.append(0)
            continue
        v = round(v * random.uniform(0.95, 1.08), 2)
        k = (im["id"] + a) % 17
        if k == 0:
            vals.append(f"R$ {v:,.2f}".replace(",", "X").replace(".", ",").replace("X", "."))
        elif k == 3:
            vals.append(f"R$ {v:.2f}".replace(".", ","))     # espaço não separável
        elif k == 7:
            vals.append("-")
        elif k == 11 and a == 2026:
            vals.append("APROVADO")
        else:
            vals.append(v)
    # número de chamado digitado no lugar do valor (2022)
    if im["id"] == 12:
        vals[ANOS_CCIR.index(2022)] = 900111
    if im["id"] == 34:
        vals[ANOS_CCIR.index(2022)] = "900222"
    linha += vals + [random.randint(500000, 599999), None,
                     "CRIAR" if im["id"] == IRREGULAR else None]
    wc.append(linha)
wc.append(["TOTAL"] + [None] * 11 +
          [f"=SUM({wc.cell(1, c).column_letter}2:{wc.cell(1, c).column_letter}{len(imoveis) + 1})"
           for c in range(13, 13 + len(ANOS_CCIR))])
wc.append([])  # linha vazia (o ETL descarta)

# ============================================================== FISCALIZAÇÃO
wf = wb.create_sheet("FISCALIZAÇÃO-ITR")
cab_fis = ["ANO", "FAZENDA", "ESTADO", "EMPRESA PAGADORA", "TERMO DE INTIMAÇÃO FISCAL",
           "RECEBIDO AOS", "ENVIADO AOS", "TERMO DE CONSTATAÇÃO E INTIMAÇÃO", "RECEBIDO AOS2",
           "ENVIADO AOS3", "NOTIFICAÇÃO DE LANÇAMENTO", "RECEBIDO AOS4", "ENVIADO AOS5",
           "VALOR PAGO", "COF", "OBSERVAÇÕES"]
wf.append(cab_fis)
import datetime as dt
# mesmas fazendas com grafias diferentes: o ETL unifica pela distância de Levenshtein
grafias = {
    "BOA VISTA": ["BOA VISTA", "FAZENDA BOA VISTA", "BOA VISTTA"],
    "SANTA LUZIA I": ["SANTA LUZIA I"],
    "SANTA LUZIA II": ["SANTA LUZIA II", "FAZENDA SANTA LUZIA II"],   # I x II não se juntam
    "ÁGUA LIMPA": ["ÁGUA LIMPA", "AGUA LIMPA"],
    "RIBEIRÃO FUNDO": ["RIBEIRÃO FUNDO", "RIBEIRAO FUNDO", "RIBEIRÃO FUNDOO"],
    "CACHOEIRINHA": ["CACHOEIRINHA"],
    "VEREDA BONITA": ["VEREDA BONITA", "VEREDA  BONITA"],
}
seq = 11
for ano in range(2017, 2026):
    for faz, variantes in random.sample(list(grafias.items()), 3):
        im = next(x for x in imoveis if x["nome"] == f"FAZENDA {faz}")
        rec = dt.datetime(ano + 3, random.randint(1, 12), random.randint(1, 27))
        valor = round(random.uniform(1500, 60000), 2)
        pesos = [8] + [1] * (len(variantes) - 1)      # grafia certa é a mais comum
        wf.append([ano, random.choices(variantes, pesos)[0], im["uf"], im["pag"][0],
                   f"TIF-{ano + 3}-{seq:05d}", rec, rec + dt.timedelta(days=1),
                   f"TCI-{ano + 3}-{seq + 30:05d}", rec + dt.timedelta(days=5), None,
                   f"NL-{ano + 3}-{seq + 60:05d}" if random.random() < 0.7 else "?",
                   None, None,
                   "?" if seq % 9 == 0 else valor,
                   f"COF-{random.randint(1000000, 9999999):010d}", None])
        seq += 1
wf.add_table(Table(displayName="FISCALIZAÇÃO", ref=f"A1:P{wf.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleMedium7", showRowStripes=True)))

# ======================================== DECLARAÇÃO VTN (PAGO x SIMULADO 2025)
wd = wb.create_sheet("ITR 2025 (DECLARAÇÃO VTN)")
cab_dec = ["ID", "Nome da Fazenda", "Matrícula", "Cidade", "UF", "Metragem HA", "Ano",
           "Valor HA/Terra Nua (R$)", "Valor Total Terra Nua (R$)", "Área Tributável HA",
           "VTN Tributável", "Alíquota", "ITR Devido (R$)", "Observações",
           "ITR Oficial (BASE_ITR_OFICIAL)"]
wd.append(cab_dec)
amostra = [im for im in imoveis if valor_2025.get(im["nome"]) and im["id"] not in NIRFS_FORA][:20]
r = 2
for k, im in enumerate(amostra):
    area = round(im["area"], 1)
    trib = round(area * random.uniform(0.55, 0.85), 1)
    aliq = random.choice([0.0003, 0.0007, 0.001, 0.0015])
    oficial = valor_2025[im["nome"]]
    # valor/ha declarado coerente com o ITR pago: ITR = VTN/ha x área tributável x alíquota
    vha_decl = round(oficial / (trib * aliq), 2)
    # PAGO
    wd.append(["ITR PAGO", im["nome"], im["matricula"], im["cidade"], im["uf"], area, 2025,
               vha_decl, f"=F{r}*H{r}", trib, f"=I{r}*(J{r}/F{r})", aliq,
               f"=IF(ISNUMBER(O{r}),O{r},K{r}*L{r})", None, oficial])
    r += 1
    if k == 5:          # caso "Sem linha SIMULADO"
        continue
    nome_sim = im["nome"] + " II" if k == 9 else im["nome"]          # "Conferir dados"
    vha_sim = 0 if k == 13 else round(vha_decl * random.uniform(1.1, 2.4), 2)  # "Sem VTN de referência"
    wd.append(["ITR SIMULADO", nome_sim, im["matricula"], im["cidade"], im["uf"], area, 2025,
               vha_sim, f"=F{r}*H{r}", trib, f"=I{r}*(J{r}/F{r})", aliq,
               f"=IF(ISNUMBER(O{r}),O{r},K{r}*L{r})"])
    r += 1
wd.add_table(Table(displayName="DECLARAÇÃO", ref=f"A1:O{wd.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleMedium7", showRowStripes=True)))

# ==================================================== RESUMO DECLARADO-SIMULADO
wr = wb.create_sheet("RESUMO DECLARADO-SIMULADO 2025")
cab_res = ["Nome da Fazenda", "Matrícula", "Cidade", "UF", "Metragem HA", "Ano",
           "Valor HA/Terra Nua Declarado(R$)-Simulado", "VTN Declarado - Simulado",
           "VTN Tributável Declarado - Simulado", "ITR Declarado", "ITR Simulado",
           "ITR Devido Declarado - Simulado"]
wr.append(cab_res)
D = "'ITR 2025 (DECLARAÇÃO VTN)'!"
# percorre a aba de declaração para achar os pares
linhas_dec = list(wd.iter_rows(min_row=2, values_only=True))
rr = 2
for idx, row in enumerate(linhas_dec):
    if row[0] != "ITR PAGO":
        continue
    lp = idx + 2
    tem_sim = idx + 1 < len(linhas_dec) and linhas_dec[idx + 1][0] == "ITR SIMULADO"
    ls = lp + 1
    if tem_sim:
        wr.append([row[1], row[2], row[3], row[4], row[5], 2025,
                   f"={D}H{ls}-{D}H{lp}", f"={D}I{ls}-{D}I{lp}", f"={D}K{ls}-{D}K{lp}",
                   f"={D}M{lp}", f"={D}M{ls}", f"={D}M{ls}-{D}M{lp}"])
    else:
        wr.append([row[1], row[2], row[3], row[4], row[5], 2025,
                   None, None, None, f"={D}M{lp}", None, None])
    rr += 1
# 2 fazendas que só existem no RESUMO (status "Só no RESUMO" no ETL)
for im in [x for x in imoveis if x not in amostra and valor_2025.get(x["nome"])][:2]:
    wr.append([im["nome"], im["matricula"], im["cidade"], im["uf"], round(im["area"], 1), 2025,
               None, None, None, valor_2025[im["nome"]], None, None])
wr.add_table(Table(displayName="RESUMO", ref=f"A1:L{wr.max_row}",
                   tableStyleInfo=TableStyleInfo(name="TableStyleMedium7", showRowStripes=True)))

# ============================================================= LEIA-ME (aba)
wl = wb.create_sheet("LEIA-ME", 0)
texto = [
    "IMPOSTOS_FICTICIO.xlsx · dados 100% inventados",
    "",
    "Esta planilha tem a MESMA estrutura (abas, colunas e tabelas) da base real usada no projeto,",
    "mas todos os nomes, CNPJs, NIRFs, matrículas, municípios e valores foram gerados aleatoriamente.",
    "Qualquer semelhança com imóveis ou empresas reais é coincidência.",
    "",
    "As 'sujeiras' da base real foram reproduzidas de propósito, para o ETL ter o que tratar:",
    "• NIRF '-' em 4 imóveis (motivo da chave substituta ID_IMOVEL_ITR)",
    "• linha 'VALORES TOTAIS' no meio dos dados (BASE_ITR_OFICIAL)",
    "• 'SJV' abreviado no lugar de 'SÃO JOSÉ DO VALE'",
    "• valores do CCIR como texto ('R$ 1.234,56'), com espaço não separável, '-' e 'APROVADO'",
    "• números de chamado digitados no lugar do valor do CCIR em 2022 (900111 e 900222)",
    "• nomes de fazenda com erro de digitação na aba de fiscalização ('BOA VISTTA', 'AGUA LIMPA')",
    "• '?' no lugar de valor pago e de número de notificação",
    "• pares PAGO x SIMULADO incompletos ou divergentes na declaração de VTN",
    "",
    "Abas: BASE_ITR_OFICIAL (tabela tbl_ITR) · BASE_CCIR_OFICIAL · FISCALIZAÇÃO-ITR (tabela FISCALIZAÇÃO)",
    "· ITR 2025 (DECLARAÇÃO VTN) (tabela DECLARAÇÃO) · RESUMO DECLARADO-SIMULADO 2025 (tabela RESUMO)",
]
for i, t in enumerate(texto, 1):
    wl.cell(i, 1, t).font = Font(name="Arial", size=11, bold=(i == 1))
wl.column_dimensions["A"].width = 110

# ------------------------------------------------------------------ formato
for sh in wb.worksheets:
    if sh.title == "LEIA-ME":
        continue
    for row in sh.iter_rows():
        for cell in row:
            cell.font = FONT
    for cell in sh[1]:
        cell.font = HEAD
        cell.fill = FILL
        cell.alignment = Alignment(wrap_text=True, vertical="center")
    for col in sh.iter_cols(min_row=1, max_row=1):
        sh.column_dimensions[col[0].column_letter].width = 16
    sh.freeze_panes = "A2"
for sh in (ws, wc):
    for row in sh.iter_rows(min_row=2):
        for cell in row:
            h = sh.cell(1, cell.column).value or ""
            if h.startswith("VALOR") and isinstance(cell.value, (int, float)):
                cell.number_format = '#,##0.00'

wb.save(OUT)
print("ok", OUT, "ITR:", n_itr, "imóveis")
