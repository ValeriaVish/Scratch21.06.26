public class XMLHandler {
    // Constructor
    public XMLHandler() {
    }

    // Parse XML string into Dom.XmlNode or return as string
    public Object parseXML(String fileData, Boolean asTree) {
        if (!asTree) {
            return fileData;
        }
        Dom.Document doc = new Dom.Document();
        doc.load(fileData);
        return doc.getRootElement();
    }

    // Create elements from a dictionary and append to a parent node
    public void createElements(Dom.XmlNode parent, Map<String, Object> data) {
        for (String key : data.keySet()) {
            String cleanKey = key.replace('_', '');
            Object value = data.get(key);

            if (value instanceof Map<String, Object>) {
                Dom.XmlNode child = parent.addChildElement(
                    cleanKey,
                    null,
                    null
                );
                createElements(child, (Map<String, Object>) value);
            } else if (value instanceof List<Object>) {
                List<Object> valueList = (List<Object>) value;
                for (Object item : valueList) {
                    if (item instanceof Map<String, Object>) {
                        Dom.XmlNode child = parent.addChildElement(
                            cleanKey,
                            null,
                            null
                        );
                        createElements(child, (Map<String, Object>) item);
                    } else {
                        parent.addChildElement(cleanKey, null, null)
                            .addTextNode(String.valueOf(item));
                    }
                }
            } else {
                if (value == null || value == '') {
                    Dom.XmlNode child = parent.addChildElement(
                        cleanKey,
                        null,
                        null
                    );
                    if (
                        cleanKey !=
                        'MISPAR-TELEPHONE-KAVI-ISH-KESHER-SHOLECH' &&
                        cleanKey != 'MISPAR-ZIHUI-ETZEL-YATZRAN-NIMAAN'
                    ) {
                        child.setAttribute('xsi:nil', 'true');
                    }
                } else {
                    parent.addChildElement(cleanKey, null, null)
                        .addTextNode(String.valueOf(value));
                }
            }
        }
    }

    // Create a new XML document with a root element
    public Dom.Document createDocument(String rootTag) {
        Dom.Document doc = new Dom.Document();
        doc.createRootElement(rootTag, null, null);
        return doc;
    }

    @TestVisible
    // Convert Dom.Document to a string
    public String toString(Dom.Document doc, Boolean indentation) {
        String rawXml = doc.toXmlString();
        if (indentation) {
            return rawXml;
        } else {
            return rawXml;
        }
    }

    @TestVisible
    // Helper method to repeat a string
    private String repeat(String s, Integer count) {
        String result = '';
        for (Integer i = 0; i < count; i++) {
            result += s;
        }
        return result;
    }

    public Map<String, Object> serializeEventWrapperToMap(
        MislakaEventWrapper.main eventWrapper,
        String event
    ) {
        Map<String, Object> dataMap = new Map<String, Object>();

        // Serialize KoteretKovetz object
        if (eventWrapper.KoteretKovetz != null) {
            Map<String, Object> koteretKovetzMap = new Map<String, Object>();
            koteretKovetzMap.put(
                'SUG-MIMSHAK',
                eventWrapper.KoteretKovetz.SUG_MIMSHAK
            );
            koteretKovetzMap.put(
                'MISPAR-GIRSAT-XML',
                eventWrapper.KoteretKovetz.MISPAR_GIRSAT_XML
            );
            koteretKovetzMap.put(
                'TAARICH-BITZUA',
                eventWrapper.KoteretKovetz.TAARICH_BITZUA
            );
            koteretKovetzMap.put(
                'KOD-SVIVAT-AVODA',
                eventWrapper.KoteretKovetz.KOD_SVIVAT_AVODA
            );
            koteretKovetzMap.put(
                'MISPAR-HAKOVETZ',
                eventWrapper.KoteretKovetz.MISPAR_HAKOVETZ
            );
            koteretKovetzMap.put(
                'MISPAR-SIDURI',
                eventWrapper.KoteretKovetz.MISPAR_SIDURI
            );

            // Serialize NetuneiGoremSholech object
            if (eventWrapper.KoteretKovetz.NetuneiGoremSholech != null) {
                Map<String, Object> netuneiGoremSholechMap = new Map<String, Object>();
                netuneiGoremSholechMap.put(
                    'KOD-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.KOD_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'SUG-MEZAHE-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.SUG_MEZAHE_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'MISPAR-ZIHUI-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'SHEM-GOREM-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.SHEM_GOREM_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'SHEM-PRATI-ISH-KESHER-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.SHEM_PRATI_ISH_KESHER_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'SHEM-MISHPACHA-ISH-KESHER-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.SHEM_MISHPACHA_ISH_KESHER_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'MISPAR-TELEPHONE-KAVI-ISH-KESHER-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.MISPAR_TELEPHONE_KAVI_ISH_KESHER_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'E-MAIL-ISH-KESHER-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.E_MAIL_ISH_KESHER_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'MISPAR-CELLULARI-ISH-KESHER-SHOLECH',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.MISPAR_CELLULARI_ISH_KESHER_SHOLECH
                );
                netuneiGoremSholechMap.put(
                    'MISPAR-ZIHUI-ETZEL-YATZRAN-NIMAAN',
                    eventWrapper.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN
                );

                koteretKovetzMap.put(
                    'NetuneiGoremSholech',
                    netuneiGoremSholechMap
                );
            }

            // Serialize NetuneiGoremNimaan object
            if (eventWrapper.KoteretKovetz.NetuneiGoremNimaan != null) {
                Map<String, Object> netuneiGoremNimaanMap = new Map<String, Object>();
                netuneiGoremNimaanMap.put(
                    'KOD-NIMAAN',
                    eventWrapper.KoteretKovetz.NetuneiGoremNimaan.KOD_NIMAAN
                );
                netuneiGoremNimaanMap.put(
                    'SUG-MEZAHE-NIMAAN',
                    eventWrapper.KoteretKovetz.NetuneiGoremNimaan.SUG_MEZAHE_NIMAAN
                );
                netuneiGoremNimaanMap.put(
                    'MISPAR-ZIHUI-NIMAAN',
                    eventWrapper.KoteretKovetz.NetuneiGoremNimaan.MISPAR_ZIHUI_NIMAAN
                );
                netuneiGoremNimaanMap.put(
                    'MISPAR-ZIHUI-ETZEL-YATZRAN-NIMAAN',
                    eventWrapper.KoteretKovetz.NetuneiGoremNimaan.MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN
                );

                koteretKovetzMap.put(
                    'NetuneiGoremNimaan',
                    netuneiGoremNimaanMap
                );
            }

            dataMap.put('KoteretKovetz', koteretKovetzMap);
        }

        // Serialize GufHamimshak object
        if (eventWrapper.GufHamimshak != null) {
            Map<String, Object> gufHamimshakMap = new Map<String, Object>();

            // Serialize YeshutGoremPoneLemislaka object
            if (eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka != null) {
                Map<String, Object> yeshutGoremPoneLemislakaMap = new Map<String, Object>();
                yeshutGoremPoneLemislakaMap.put(
                    'SUG-PONE',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.SUG_PONE
                );
                yeshutGoremPoneLemislakaMap.put(
                    'SUG-KOD-MEZAHE-PONE',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.SUG_KOD_MEZAHE_PONE
                );
                yeshutGoremPoneLemislakaMap.put(
                    'MISPAR-MEZAHE-PONE',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_PONE
                );
                yeshutGoremPoneLemislakaMap.put(
                    'SHEM-GOREM-PONE',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_GOREM_PONE
                );
                yeshutGoremPoneLemislakaMap.put(
                    'MISPAR-MEZAHE-METAFEL',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_METAFEL
                );
                yeshutGoremPoneLemislakaMap.put(
                    'SHEM-PRATI-PONE-LEMISLAKA',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_PRATI_PONE_LEMISLAKA
                );
                yeshutGoremPoneLemislakaMap.put(
                    'SHEM-MISHPACHA-PONE-LEMISLAKA',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_MISHPACHA_PONE_LEMISLAKA
                );
                yeshutGoremPoneLemislakaMap.put(
                    'MISPAR-TELEPHONE-KAVI-PONE-LEMISLAKA',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_TELEPHONE_KAVI_PONE_LEMISLAKA
                );
                yeshutGoremPoneLemislakaMap.put(
                    'E-MAIL-PONE-LEMISLAKA',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.E_MAIL_PONE_LEMISLAKA
                );
                yeshutGoremPoneLemislakaMap.put(
                    'MISPAR-CELLULARI',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_CELLULARI
                );
                yeshutGoremPoneLemislakaMap.put(
                    'MISPAR-ZIHUI-PNIMI-ETZEL-YATZRAN',
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_ZIHUI_PNIMI_ETZEL_YATZRAN
                );

                // Serialize YeshutLakoachMeidaBsisi
                if (
                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi !=
                    null
                ) {
                    Map<String, Object> yeshutLakoachMeidaBsisiMap = new Map<String, Object>();
                    yeshutLakoachMeidaBsisiMap.put(
                        'SUG-LAKOACH',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_LAKOACH
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'SUG-MEZAHE-LAKOACH',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_MEZAHE_LAKOACH
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'MISPAR-MEZAHE-LAKOACH',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.MISPAR_MEZAHE_LAKOACH
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'SHEM-PRATI-LAKOACH',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_PRATI_LAKOACH
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'SHEM-MISHPACHA-LAKOACH',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_MISHPACHA_LAKOACH
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'SHEM-MAASIK',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_MAASIK
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'KOD-MEZAHE-MAASIK-ETZEL-YATZRAN',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.KOD_MEZAHE_MAASIK_ETZEL_YATZRAN
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'KOD-MEDINA',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.KOD_MEDINA
                    );
                    yeshutLakoachMeidaBsisiMap.put(
                        'TAARICH-LEIDA',
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.TAARICH_LEIDA
                    );
                    yeshutGoremPoneLemislakaMap.put(
                        'YeshutLakoachMeidaBsisi',
                        yeshutLakoachMeidaBsisiMap
                    );
                    if (
                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua !=
                        null
                    ) {
                        Map<String, Object> Eirua = new Map<String, Object>();
                        yeshutLakoachMeidaBsisiMap.put('Eirua', Eirua);
                        if (
                            eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua !=
                            null
                        ) {
                            Map<String, Object> KodEirua = new Map<String, Object>();
                            Map<String, Object> mismachim = new Map<String, Object>();
                            KodEirua.put(
                                'KOD-EIRUA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_EIRUA
                            );
                            KodEirua.put(
                                'MISPAR-MEZAHE-RESHUMA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MEZAHE_RESHUMA
                            );
                            KodEirua.put(
                                'MISPAR-MISLAKA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA
                            );
                            KodEirua.put(
                                'MISPAR-MISLAKA-LPNIIYA-CHOZORET',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA_LPNIIYA_CHOZORET
                            );
                            KodEirua.put(
                                'OFEN-HAAVARAT-MEIDA-MIMISLLAKA-LELAKOACH',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.OFEN_HAAVARAT_MEIDA_MIMISLLAKA_LELAKOACH
                            );
                            KodEirua.put(
                                'TAARICH-NECHONUT-MEIDA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.TAARICH_NECHONUT_MEIDA
                            );
                            KodEirua.put(
                                'MAANE-ACHZAKOT',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MAANE_ACHZAKOT
                            );
                            KodEirua.put(
                                'DOCH-BEINAIM',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.DOCH_BEINAIM
                            );
                            KodEirua.put(
                                'MISPAR-MISLAKA-LEBITUL',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA_LEBITUL
                            );
                            KodEirua.put(
                                'BAKASHA-MITMASHECHET',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.BAKASHA_MITMASHECHET
                            );
                            KodEirua.put(
                                'TADIRUT-BAKASHA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.TADIRUT_BAKASHA
                            );
                            KodEirua.put(
                                'HAZHARAT-MAASIK-H-P-KASUR',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.HAZHARAT_MAASIK_H_P_KASUR
                            );
                            KodEirua.put(
                                'ISUR-OVED-PIZUIM',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ISUR_OVED_PIZUIM
                            );
                            KodEirua.put(
                                'RIANUN-FISHING',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.RIANUN_FISHING
                            );
                            KodEirua.put(
                                'KOD-ZIHUI-OVED-BAMISLAKA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_ZIHUI_OVED_BAMISLAKA
                            );
                            KodEirua.put(
                                'ZIHUI-HOSHECH-BAMISLAKA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ZIHUI_HOSHECH_BAMISLAKA
                            );
                            KodEirua.put(
                                'NITAN-LEYADEA-BAAL-RISHAYON',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.NITAN_LEYADEA_BAAL_RISHAYON
                            );
                            KodEirua.put(
                                'ASMACHTA-MISLAKA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ASMACHTA_MISLAKA
                            );
                            KodEirua.put(
                                'RESERVA-MISLAKA',
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.RESERVA_MISLAKA
                            );
                            Eirua.put('KodEirua', KodEirua);
                            if (
                                eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach !=
                                null
                            ) {
                                Map<String, Object> YipuiKoach = new Map<String, Object>();
                                KodEirua.put('YipuiKoach', YipuiKoach);
                                if (
                                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach !=
                                    null
                                ) {
                                    Map<String, Object> BakashatMefitzLeinianYipuiKoach = new Map<String, Object>();
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'TZURAF-MISMACH-YIPUI-KOACH',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TZURAF_MISMACH_YIPUI_KOACH
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'KOD-ZIHUI-YIPUI-KOACH-BEMISLAKA',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.KOD_ZIHUI_YIPUI_KOACH_BEMISLAKA
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MISMACH-ZIHUI',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISMACH_ZIHUI
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'SUG-BAKASHAT-MEFITZ-LEEINIAN-YIPUI-KOACH',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SUG_BAKASHAT_MEFITZ_LEEINIAN_YIPUI_KOACH
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'KAYAM-MUTZAR-MUCHRAG',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.KAYAM_MUTZAR_MUCHRAG
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'TAARICH-CHTIMA-LAKOACH',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TAARICH_CHTIMA_LAKOACH
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'TAARICH-CHTIMA-BAAL-RISHAION',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TAARICH_CHTIMA_BAAL_RISHAION
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'TOKEF-YIPUI-KOACH',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TOKEF_YIPUI_KOACH
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MOED-PKIHA',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MOED_PKIHA
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'HARSHAA-LEMASHKANTA',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.HARSHAA_LEMASHKANTA
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'ATAR-MEUVTACH',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.ATAR_MEUVTACH
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'ERETZ',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.ERETZ
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'SHEM-YISHUV',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SHEM_YISHUV
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'SEMEL-YESHUV',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SEMEL_YESHUV
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'SHEM-RECHOV',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SHEM_RECHOV
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MISPAR-BAIT',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_BAIT
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MISPAR-KNISA',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_KNISA
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MISPAR-DIRA',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_DIRA
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MIKUD',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MIKUD
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'TA-DOAR',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TA_DOAR
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'NISPACH-D',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.NISPACH_D
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'BITUL-ARSHAA',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.BITUL_ARSHAA
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'SUG-RISHAYON',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SUG_RISHAYON
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MISPAR-RISHAYON',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_RISHAYON
                                    );
                                    BakashatMefitzLeinianYipuiKoach.put(
                                        'MISPAR-SOHEN-PNIMI-ETZEL-MOSDI',
                                        eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_SOHEN_PNIMI_ETZEL_MOSDI
                                    );

                                    Map<String, Object> AchragotVeharshot = new Map<String, Object>();
                                    YipuiKoach.put(
                                        'BakashatMefitzLeinianYipuiKoach',
                                        BakashatMefitzLeinianYipuiKoach
                                    );
                                    YipuiKoach.put(
                                        'AchragotVeharshot',
                                        AchragotVeharshot
                                    );
                                }
                                KodEirua.put('mismachim', mismachim);
                                if (
                                    event == '2100' &&
                                    eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MutzarList !=
                                    null
                                ) {
                                    List<Object> mutzarListForXml = new List<Object>();
                                    for (
                                        MislakaEventWrapper.Mutzar m : eventWrapper.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MutzarList
                                    ) {
                                        Map<String, Object> mutzarMap = new Map<String, Object>();
                                        Map<String, Object> netuneiMap = new Map<String, Object>();
                                        netuneiMap.put(
                                            'KOD-MEZAHE-YATZRAN',
                                            m.NetuneiMutzar.KOD_MEZAHE_YATZRAN
                                        );
                                        netuneiMap.put(
                                            'SUG-MUTZAR-PENSIONI',
                                            m.NetuneiMutzar.SUG_MUTZAR_PENSIONI
                                        );
                                        mutzarMap.put(
                                            'NetuneiMutzar',
                                            netuneiMap
                                        );
                                        mutzarListForXml.add(mutzarMap);
                                    }
                                    KodEirua.put('Mutzar', mutzarListForXml);
                                }
                            }
                        }
                    }
                }

                gufHamimshakMap.put(
                    'YeshutGoremPoneLemislaka',
                    yeshutGoremPoneLemislakaMap
                );
            }

            dataMap.put('GufHamimshak', gufHamimshakMap);
        }

        if (eventWrapper.ReshumatSgira != null) {
            Map<String, Object> ReshumatSgira = new Map<String, Object>();
            ReshumatSgira.put(
                'MISPAR-YESHUYUT-LAKOACH-BAKOVETZ',
                eventWrapper.ReshumatSgira.MISPAR_YESHUYUT_LAKOACH_BAKOVETZ
            );
            ReshumatSgira.put(
                'MISPAR-BAKASHOT',
                eventWrapper.ReshumatSgira.MISPAR_BAKASHOT
            );
            dataMap.put('ReshumatSgira', ReshumatSgira);
        }

        return dataMap;
    }
}