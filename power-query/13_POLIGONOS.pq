// =============================================================================
// POLIGONOS  ·  points and area of the property polygons (Azure Maps)
// -----------------------------------------------------------------------------
// EN: In production this query read a separate workbook with the coordinates
//     of each property polygon, used by the Azure Maps visual.
//     The coordinates are NOT published (they reveal where the properties are),
//     and no fictitious coordinate file is included. The query is shown only
//     as a reference; disable it if you rebuild the report from /data.
// PT: Coordenadas reais não foram publicadas. Consulta mantida só como
//     referência.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents("<path>\centroides_poligonos_azure_maps.xlsx"), null, true),

    TabelaPontosPoligonos_Table =
        Fonte{[Item = "TabelaPontosPoligonos", Kind = "Table"]}[Data],

    #"Tipo Alterado" =
        Table.TransformColumnTypes(
            TabelaPontosPoligonos_Table,
            {
                {"id_poligono", Int64.Type}, {"name", type text},
                {"latitude", type number}, {"longitude", type number},
                {"latitude_centroide", type number}, {"longitude_centroide", type number},
                {"fid", Int64.Type}, {"area_propriedade", type number},
                {"geometry_valida", type text}, {"ponto_dentro_poligono", type text}
            }
        ),

    #"Outras Colunas Removidas" =
        Table.SelectColumns(
            #"Tipo Alterado",
            {"area_propriedade", "longitude", "latitude", "id_poligono"}
        )
in
    #"Outras Colunas Removidas"
