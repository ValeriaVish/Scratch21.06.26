public with sharing class EventXMLCreator implements Queueable, Database.AllowsCallouts {
    private XMLHandler xmlHandler;
    private String recordId;
    private List<String> carriers;
    private String userId;
    private String event;

    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    // Constructor
    public EventXMLCreator(
        String recordId,
        String userId,
        String event,
        List<String> carriers
    ) {
        this.xmlHandler = new XMLHandler();
        this.recordId = recordId;
        this.userId = userId;
        this.event = event;
        this.carriers = carriers;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void execute(QueueableContext context) {
        List<Account> carriersRecords;

        List<User> users = [
            SELECT
                Id,
                Name,
                firstName,
                lastName,
                Agency_Vat_Number__c,
                Mislaka_City__c,
                Mislaka_Street__c,
                Mislaka_House_Number__c,
                Zip_Code__c,
                Events_Use_Vat__c,
                Company__c,
                Mislaka_Phone__c
            FROM User
            WHERE Id = :userId
            LIMIT 1
        ];

        List<Contact> contacts = [
            SELECT Id, Name, National_ID__c, LastName, FirstName
            FROM Contact
            WHERE Id = :recordId
            LIMIT 1
        ];

        List<Finance_Consult__c> finances = [
            SELECT
                Id,
                Name,
                First_Name__c,
                Last_Name__c,
                National_ID_VAT_Number__c
            FROM Finance_Consult__c
            WHERE Id = :recordId
            LIMIT 1
        ];

        Map<String, Object> data = new Map<String, Object>();
        User user;
        Load_Identifier__c log;

        if (!carriers.isEmpty()) {
            carriersRecords = [
                SELECT Id, Vat_Number__c
                FROM Account
                WHERE Vat_Number__c IN :carriers
            ];
        }

        if (event != '2100') {
            Id logMislakaRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();

            log = new Load_Identifier__c();
            log.ProFin__Mode__c = 'Automatic';
            log.RecordTypeId = logMislakaRecordTypeId;
        }

        if (!users.isEmpty()) {
            user = users[0];
            if (user.Agency_Vat_Number__c == null) {
                pub.publishNotification(
                    'שגיאה בהפקת מסלקה חסר מזהה סוכנות' +
                    user.Agency_Vat_Number__c,
                    user.Id,
                    null,
                    user.Id
                );
                return;
            }
            data.put('agencyVatNumber', user.Agency_Vat_Number__c);
        }

        if (!finances.isEmpty()) {
            Finance_Consult__c finance = finances[0];
            log.Potential__c = finance.Id;
            data.put('Id', finance.Id);
            data.put(
                'Name',
                finance.First_Name__c + ' ' + finance.Last_Name__c
            );
            data.put('firstName', finance.First_Name__c);
            data.put('lastName', finance.Last_Name__c);
            data.put('national_id', finance.ProFin__National_ID_VAT_Number__c);
        }

        if (!contacts.isEmpty()) {
            Contact contact = (Contact) contacts[0];
            log.Insured_Person__c = contact.Id;
            data.put('Id', contact.Id);
            data.put('Name', contact.Name);
            data.put('firstName', contact.FirstName);
            data.put('lastName', contact.LastName);
            data.put('national_id', contact.National_ID__c);
        }

        if (event == '2100') {
            handle2100(user, carriersRecords);
        } else if (event == '9100') {
            handle9100(data, user, log);
        }
    }

    private void handle9100(
        Map<String, Object> data,
        User user,
        Load_Identifier__c log
    ) {
        List<Load_Identifier__c> logsList = new List<Load_Identifier__c>();
        List<String> xmlList = new List<String>();
        List<String> xmlNamesList = new List<String>();
        List<Blob> filesContents = new List<Blob>();
        String identifierType;
        if (user.Events_Use_Vat__c) {
            identifierType = '1';
        } else {
            identifierType = '3';
        }

        log.Event_Type__c = '9100';
        MislakaEventWrapper.main mainEvent = new MislakaEventWrapper.main();
        Dom.Document doc = xmlHandler.createDocument('Mimshak');
        Dom.XmlNode root = doc.getRootElement();
        root.setAttribute(
            'xmlns:xsi',
            'http://www.w3.org/2001/XMLSchema-instance'
        );

        String taarichBitzua = getCurrentDatetime(true, null);
        String misparHakovetz =
            setValueTemplate(taarichBitzua, 21, false) +
            user.Agency_Vat_Number__c +
            '0001';

        mainEvent.KoteretKovetz = new MislakaEventWrapper.KoteretKovetz();
        mainEvent.KoteretKovetz.SUG_MIMSHAK = '6';
        mainEvent.KoteretKovetz.MISPAR_GIRSAT_XML = '007';
        mainEvent.KoteretKovetz.TAARICH_BITZUA = taarichBitzua; // Example date
        mainEvent.KoteretKovetz.KOD_SVIVAT_AVODA = '2';
        mainEvent.KoteretKovetz.MISPAR_HAKOVETZ = misparHakovetz;
        mainEvent.KoteretKovetz.MISPAR_SIDURI = '1';

        // Populate NetuneiGoremSholech
        mainEvent.KoteretKovetz.NetuneiGoremSholech = new MislakaEventWrapper.NetuneiGoremSholech();
        mainEvent.KoteretKovetz.NetuneiGoremSholech.KOD_SHOLECH = '3';
        mainEvent.KoteretKovetz.NetuneiGoremSholech.SUG_MEZAHE_SHOLECH = identifierType;
        mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_SHOLECH = user.Agency_Vat_Number__c;
        mainEvent.KoteretKovetz.NetuneiGoremSholech.SHEM_GOREM_SHOLECH = user.Name;
        mainEvent.KoteretKovetz.NetuneiGoremSholech.SHEM_PRATI_ISH_KESHER_SHOLECH = user.firstName;
        mainEvent.KoteretKovetz.NetuneiGoremSholech.SHEM_MISHPACHA_ISH_KESHER_SHOLECH = user.lastName;
        mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_TELEPHONE_KAVI_ISH_KESHER_SHOLECH = user.Mislaka_Phone__c !=
            null
            ? String.valueOf(user.Mislaka_Phone__c)
            : '';
        mainEvent.KoteretKovetz.NetuneiGoremSholech.E_MAIL_ISH_KESHER_SHOLECH = 'idan@productive.co.il';
        mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_CELLULARI_ISH_KESHER_SHOLECH = '0506582131';
        mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN = '';

        // Populate NetuneiGoremNimaan
        mainEvent.KoteretKovetz.NetuneiGoremNimaan = new MislakaEventWrapper.NetuneiGoremNimaan();
        mainEvent.KoteretKovetz.NetuneiGoremNimaan.KOD_NIMAAN = '2';
        mainEvent.KoteretKovetz.NetuneiGoremNimaan.SUG_MEZAHE_NIMAAN = '1';
        mainEvent.KoteretKovetz.NetuneiGoremNimaan.MISPAR_ZIHUI_NIMAAN = '514813450';
        mainEvent.KoteretKovetz.NetuneiGoremNimaan.MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN = '';

        // Populate GufHamimshak
        mainEvent.GufHamimshak = new MislakaEventWrapper.GufHamimshak();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka = new MislakaEventWrapper.YeshutGoremPoneLemislaka();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SUG_PONE = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SUG_KOD_MEZAHE_PONE = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_PONE = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_GOREM_PONE = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_METAFEL = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_PRATI_PONE_LEMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_MISHPACHA_PONE_LEMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_TELEPHONE_KAVI_PONE_LEMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.E_MAIL_PONE_LEMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_CELLULARI = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_ZIHUI_PNIMI_ETZEL_YATZRAN = '';

        // Populate YeshutLakoachMeidaBsisi
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi = new MislakaEventWrapper.YeshutLakoachMeidaBsisi();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_LAKOACH = '1';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_MEZAHE_LAKOACH = '3';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.MISPAR_MEZAHE_LAKOACH = String.valueOf(
            data.get('national_id')
        );
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_PRATI_LAKOACH = String.valueOf(
            data.get('firstName')
        );
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_MISHPACHA_LAKOACH = String.valueOf(
            data.get('lastName')
        );
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_MAASIK = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.KOD_MEZAHE_MAASIK_ETZEL_YATZRAN = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.KOD_MEDINA = 'ISR';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.TAARICH_LEIDA = '';

        // Populate Eirua
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua = new MislakaEventWrapper.Eirua();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua = new MislakaEventWrapper.KodEirua();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_EIRUA = '9100';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MEZAHE_RESHUMA =
            setValueTemplate(misparHakovetz, 34, false) +
            setValueTemplate(
                String.valueOf(data.get('national_id')),
                16,
                true
            ) +
            setValueTemplate('', 16, true) +
            '91000001';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA_LPNIIYA_CHOZORET = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.OFEN_HAAVARAT_MEIDA_MIMISLLAKA_LELAKOACH = '2';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.TAARICH_NECHONUT_MEIDA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MAANE_ACHZAKOT = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.DOCH_BEINAIM = '2';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA_LEBITUL = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.BAKASHA_MITMASHECHET = '1';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.TADIRUT_BAKASHA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.HAZHARAT_MAASIK_H_P_KASUR = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ISUR_OVED_PIZUIM = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.RIANUN_FISHING = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_ZIHUI_OVED_BAMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ZIHUI_HOSHECH_BAMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.NITAN_LEYADEA_BAAL_RISHAYON = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ASMACHTA_MISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.RESERVA_MISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.mismachim = new MislakaEventWrapper.mismachim();

        // Populate YipuiKoach
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach = new MislakaEventWrapper.YipuiKoach();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach = new MislakaEventWrapper.BakashatMefitzLeinianYipuiKoach();
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TZURAF_MISMACH_YIPUI_KOACH = '2';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.KOD_ZIHUI_YIPUI_KOACH_BEMISLAKA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISMACH_ZIHUI = '2';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SUG_BAKASHAT_MEFITZ_LEEINIAN_YIPUI_KOACH = '1';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.KAYAM_MUTZAR_MUCHRAG = '2';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TAARICH_CHTIMA_LAKOACH = getCurrentDatetime(
            false,
            null
        );
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TAARICH_CHTIMA_BAAL_RISHAION = getCurrentDatetime(
            false,
            null
        );
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TOKEF_YIPUI_KOACH = '1';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MOED_PKIHA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.HARSHAA_LEMASHKANTA = '2';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.ATAR_MEUVTACH = '1';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.ERETZ = 'ישראל';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SHEM_YISHUV = user.Mislaka_City__c;
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SEMEL_YESHUV = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SHEM_RECHOV = user.Mislaka_Street__c;
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_BAIT = user.Mislaka_House_Number__c;
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_KNISA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_DIRA = '1';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MIKUD = user.Zip_Code__c;
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TA_DOAR = '0';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.NISPACH_D = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.BITUL_ARSHAA = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SUG_RISHAYON = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_RISHAYON = '';
        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_SOHEN_PNIMI_ETZEL_MOSDI = '';

        mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.AchragotVeharshot = new MislakaEventWrapper.AchragotVeharshot();

        // Populate ReshumatSgira
        mainEvent.reshumatSgira = new MislakaEventWrapper.ReshumatSgira();
        mainEvent.reshumatSgira.MISPAR_YESHUYUT_LAKOACH_BAKOVETZ = '1';
        mainEvent.reshumatSgira.MISPAR_BAKASHOT = '1';

        // Convert mainEvent to Map
        Map<String, Object> eventMap = XMLHandler.serializeEventWrapperToMap(
            mainEvent,
            '9100'
        );

        xmlHandler.createElements(root, eventMap);

        String fileName = createFileName(
            setValueTemplate(user.Agency_Vat_Number__c, 12, true),
            'EVENTS',
            '000007',
            taarichBitzua
        );
        String xmlString = xmlHandler.toString(doc, true);

        String updatedXml = xmlString.replace(
            '<?xml version="1.0" encoding="UTF-8"?>',
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        );

        log.Name = fileName;
        log.Event_File_Content__c = updatedXml;
        log.File_Name__c = fileName;
        log.Load_Status__c = 'Waiting For Data';
        Blob fileBlob = Blob.valueOf(updatedXml);
        logsList.add(log);
        xmlList.add(updatedXml);
        xmlNamesList.add(fileName);
        filesContents.add(fileBlob);
        if (!logsList.isEmpty()) {
            Database.Insert(logsList);
            if (!Test.isRunningTest()) {
                System.enqueueJob(
                    new UploadFilesToRecordsQueueable(
                        logsList,
                        String.ValueOf(data.get('Name')),
                        '9100',
                        String.ValueOf(data.get('Id')),
                        String.valueOf(data.get('national_id')),
                        filesContents,
                        xmlList,
                        xmlNamesList
                    )
                );
            } else {
                System.debug(
                    'Skipping queue job to avoid stack overflow in tests.'
                );
            }
            pub.publishNotification(
                'בקשת פישינג מסלקה הופקה עבור ' + data.get('Name'),
                logsList[0].Id,
                null,
                user.Id
            );
        }
    }

    private void handle2100(User user, List<Account> carriers) {
        String identifierType;

        if (user.Events_Use_Vat__c) {
            identifierType = '1';
        } else {
            identifierType = '3';
        }
        List<Load_Identifier__c> logsList = new List<Load_Identifier__c>();
        List<String> xmlList = new List<String>();
        List<String> xmlNamesList = new List<String>();
        List<Blob> filesContents = new List<Blob>();
        if (!carriers.isEmpty()) {
            // 2100 spec: each carrier needs its own request file (one Mutzar
            // per file). Looping per carrier so a multi-carrier selection
            // produces a separate Load_Identifier + XML + .DAT for each,
            // instead of one consolidated file holding the full MutzarList.
            Integer counter = 0;

            Id logMislakaRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();

            for (Account carrier : carriers) {
                Load_Identifier__c log = new Load_Identifier__c();
                log.ProFin__Mode__c = 'Automatic';
                log.RecordTypeId = logMislakaRecordTypeId;
                log.Carrier__c = carrier.Id;

                log.Event_Type__c = '2100';
                MislakaEventWrapper.main mainEvent = new MislakaEventWrapper.main();
                Dom.Document doc = xmlHandler.createDocument('Mimshak');
                Dom.XmlNode root = doc.getRootElement();
                root.setAttribute(
                    'xmlns:xsi',
                    'http://www.w3.org/2001/XMLSchema-instance'
                );

                // counter advances per carrier so taarichBitzua is unique per
                // file — drives unique misparHakovetz + filename across the
                // whole selection.
                String taarichBitzua = getCurrentDatetime(true, counter);
                String misparHakovetz =
                    setValueTemplate(taarichBitzua, 21, false) +
                    user.Agency_Vat_Number__c +
                    '0001';

                mainEvent.KoteretKovetz = new MislakaEventWrapper.KoteretKovetz();
                mainEvent.KoteretKovetz.SUG_MIMSHAK = '6';
                mainEvent.KoteretKovetz.MISPAR_GIRSAT_XML = '007';
                mainEvent.KoteretKovetz.TAARICH_BITZUA = taarichBitzua; // Example date
                mainEvent.KoteretKovetz.KOD_SVIVAT_AVODA = '2';
                mainEvent.KoteretKovetz.MISPAR_HAKOVETZ = misparHakovetz;
                mainEvent.KoteretKovetz.MISPAR_SIDURI = '1';

                // Populate NetuneiGoremSholech
                mainEvent.KoteretKovetz.NetuneiGoremSholech = new MislakaEventWrapper.NetuneiGoremSholech();
                mainEvent.KoteretKovetz.NetuneiGoremSholech.KOD_SHOLECH = '3';
                mainEvent.KoteretKovetz.NetuneiGoremSholech.SUG_MEZAHE_SHOLECH = identifierType;
                mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_SHOLECH = user.Agency_Vat_Number__c;
                mainEvent.KoteretKovetz.NetuneiGoremSholech.SHEM_GOREM_SHOLECH = user.Name;
                mainEvent.KoteretKovetz.NetuneiGoremSholech.SHEM_PRATI_ISH_KESHER_SHOLECH = user.firstName;
                mainEvent.KoteretKovetz.NetuneiGoremSholech.SHEM_MISHPACHA_ISH_KESHER_SHOLECH = user.lastName;
                mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_TELEPHONE_KAVI_ISH_KESHER_SHOLECH = user.Mislaka_Phone__c !=
                    null
                    ? String.valueOf(user.Mislaka_Phone__c)
                    : '';
                mainEvent.KoteretKovetz.NetuneiGoremSholech.E_MAIL_ISH_KESHER_SHOLECH = 'idan@productive.co.il';
                mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_CELLULARI_ISH_KESHER_SHOLECH = '0506582131';
                mainEvent.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN = '';

                // Populate NetuneiGoremNimaan
                mainEvent.KoteretKovetz.NetuneiGoremNimaan = new MislakaEventWrapper.NetuneiGoremNimaan();
                mainEvent.KoteretKovetz.NetuneiGoremNimaan.KOD_NIMAAN = '2';
                mainEvent.KoteretKovetz.NetuneiGoremNimaan.SUG_MEZAHE_NIMAAN = '1';
                mainEvent.KoteretKovetz.NetuneiGoremNimaan.MISPAR_ZIHUI_NIMAAN = '514813450';
                mainEvent.KoteretKovetz.NetuneiGoremNimaan.MISPAR_ZIHUI_ETZEL_YATZRAN_NIMAAN = '';

                mainEvent.GufHamimshak = new MislakaEventWrapper.GufHamimshak();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka = new MislakaEventWrapper.YeshutGoremPoneLemislaka();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SUG_PONE = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SUG_KOD_MEZAHE_PONE = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_PONE = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_GOREM_PONE = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_METAFEL = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_PRATI_PONE_LEMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.SHEM_MISHPACHA_PONE_LEMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_TELEPHONE_KAVI_PONE_LEMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.E_MAIL_PONE_LEMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_CELLULARI = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_ZIHUI_PNIMI_ETZEL_YATZRAN = '';

                // Populate YeshutLakoachMeidaBsisi
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi = new MislakaEventWrapper.YeshutLakoachMeidaBsisi();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_LAKOACH = '3';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_MEZAHE_LAKOACH = identifierType;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.MISPAR_MEZAHE_LAKOACH = user.Agency_Vat_Number__c;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_PRATI_LAKOACH = user.firstName;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_MISHPACHA_LAKOACH = user.lastName;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SHEM_MAASIK = user.Company__c;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.KOD_MEZAHE_MAASIK_ETZEL_YATZRAN = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.KOD_MEDINA = 'ISR';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.TAARICH_LEIDA = '';

                // Populate Eirua
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua = new MislakaEventWrapper.Eirua();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua = new MislakaEventWrapper.KodEirua();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_EIRUA = '2100';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MEZAHE_RESHUMA =
                    setValueTemplate(misparHakovetz, 34, false) +
                    setValueTemplate(user.Agency_Vat_Number__c, 16, true) +
                    setValueTemplate('', 16, true) +
                    '91000001';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA_LPNIIYA_CHOZORET = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.OFEN_HAAVARAT_MEIDA_MIMISLLAKA_LELAKOACH = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.TAARICH_NECHONUT_MEIDA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MAANE_ACHZAKOT = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.DOCH_BEINAIM = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MISPAR_MISLAKA_LEBITUL = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.BAKASHA_MITMASHECHET = '1';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.TADIRUT_BAKASHA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.HAZHARAT_MAASIK_H_P_KASUR = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ISUR_OVED_PIZUIM = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.RIANUN_FISHING = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_ZIHUI_OVED_BAMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ZIHUI_HOSHECH_BAMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.NITAN_LEYADEA_BAAL_RISHAYON = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.ASMACHTA_MISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.RESERVA_MISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.mismachim = new MislakaEventWrapper.mismachim();

                // Single Mutzar per file — only the current carrier in this
                // file's MutzarList. The outer per-carrier loop produces the
                // separate files.
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MutzarList = new List<MislakaEventWrapper.Mutzar>();
                MislakaEventWrapper.Mutzar mutzar = new MislakaEventWrapper.Mutzar();
                mutzar.NetuneiMutzar = new MislakaEventWrapper.NetuneiMutzar();
                mutzar.NetuneiMutzar.KOD_MEZAHE_YATZRAN = carrier.Vat_Number__c;
                mutzar.NetuneiMutzar.SUG_MUTZAR_PENSIONI = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.MutzarList.add(
                    mutzar
                );

                // Populate YipuiKoach
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach = new MislakaEventWrapper.YipuiKoach();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach = new MislakaEventWrapper.BakashatMefitzLeinianYipuiKoach();
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TZURAF_MISMACH_YIPUI_KOACH = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.KOD_ZIHUI_YIPUI_KOACH_BEMISLAKA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISMACH_ZIHUI = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SUG_BAKASHAT_MEFITZ_LEEINIAN_YIPUI_KOACH = '1';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.KAYAM_MUTZAR_MUCHRAG = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TAARICH_CHTIMA_LAKOACH = getCurrentDatetime(
                    false,
                    null
                );
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TAARICH_CHTIMA_BAAL_RISHAION = getCurrentDatetime(
                    false,
                    null
                );
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TOKEF_YIPUI_KOACH = '1';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MOED_PKIHA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.HARSHAA_LEMASHKANTA = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.ATAR_MEUVTACH = '2';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.ERETZ = 'ישראל';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SHEM_YISHUV = user.Mislaka_City__c;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SEMEL_YESHUV = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SHEM_RECHOV = user.Mislaka_Street__c;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_BAIT = user.Mislaka_House_Number__c;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_KNISA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_DIRA = '1';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MIKUD = user.Zip_Code__c;
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.TA_DOAR = '0';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.NISPACH_D = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.BITUL_ARSHAA = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.SUG_RISHAYON = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_RISHAYON = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.BakashatMefitzLeinianYipuiKoach.MISPAR_SOHEN_PNIMI_ETZEL_MOSDI = '';
                mainEvent.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.YipuiKoach.AchragotVeharshot = new MislakaEventWrapper.AchragotVeharshot();

                // Populate ReshumatSgira — one bakasha per file (matches the
                // single Mutzar above).
                mainEvent.reshumatSgira = new MislakaEventWrapper.ReshumatSgira();
                mainEvent.reshumatSgira.MISPAR_YESHUYUT_LAKOACH_BAKOVETZ = '1';
                mainEvent.reshumatSgira.MISPAR_BAKASHOT = '1';

                // Convert mainEvent to Map
                Map<String, Object> eventMap = XMLHandler.serializeEventWrapperToMap(
                    mainEvent,
                    '2100'
                );

                xmlHandler.createElements(root, eventMap);

                String fileName = createFileName(
                    setValueTemplate(user.Agency_Vat_Number__c, 12, true),
                    'EVENTS',
                    '000007',
                    taarichBitzua
                );

                String xmlString = xmlHandler.toString(doc, true);

                String updatedXml = xmlString.replace(
                    '<?xml version="1.0" encoding="UTF-8"?>',
                    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                );

                log.Name = fileName;
                log.Event_File_Content__c = updatedXml;
                log.File_Name__c = fileName;
                log.Load_Status__c = 'Waiting For Data';
                logsList.add(log);
                Blob fileBlob = Blob.valueOf(updatedXml);
                xmlList.add(updatedXml);
                xmlNamesList.add(fileName);
                filesContents.add(fileBlob);

                counter++;
            } // end for (Account carrier : carriers)

            if (!logsList.isEmpty()) {
                Database.Insert(logsList);
                if (!Test.isRunningTest()) {
                    // Pass user/agency context so the server can look up the
                    // sender — name/recordId/nationalId. The server uses
                    // nationalId to validate the file against its Customer
                    // Directory; sending '' caused the "does not match
                    // Customer Directory" rejection on 2100 batches.
                    System.enqueueJob(
                        new UploadFilesToRecordsQueueable(
                            logsList,
                            user.Name,
                            '2100',
                            user.Id,
                            user.Agency_Vat_Number__c,
                            filesContents,
                            xmlList,
                            xmlNamesList
                        )
                    );
                } else {
                    System.debug(
                        'Skipping queue job to avoid stack overflow in tests.'
                    );
                }
            }
        }

        pub.publishNotification(
            'בקשת 2100 למסלקה הופקה עבור ' + user.Name,
            user.Id,
            null,
            user.Id
        );
    }

    private static String setValueTemplate(
        String value,
        Integer length,
        Boolean trailing
    ) {
        String zeros;
        if (value == null) {
            zeros = String.valueOf('0').repeat(length - 9);
        } else {
            zeros = String.valueOf('0').repeat(length - value.length());
        }
        if (trailing) {
            return zeros + value;
        } else {
            return value + zeros;
        }
    }

    private static String getCurrentDatetime(
        Boolean withTime,
        Integer seconds
    ) {
        DateTime currentDate = DateTime.now();
        if (withTime) {
            if (seconds != null) {
                DateTime updatedDateTime = currentDate.addSeconds(seconds);
                return updatedDateTime.format('yyyyMMddHHmmss');
            }
            return currentDate.format('yyyyMMddHHmmss');
        } else {
            return currentDate.format('yyyyMMdd');
        }
    }

    private static String createFileName(
        String senderID,
        String interfaceType,
        String interfaceVersion,
        String dateTimeString
    ) {
        String filename = '001';
        filename += senderID;
        filename += interfaceType;
        filename += interfaceVersion;
        filename += dateTimeString;
        filename += '0001.DAT';
        return filename;
    }

    public class UploadFilesToRecordsQueueable implements Queueable {
        private List<SObject> records;
        private String name;
        private String eventType;
        private String recordId;
        private String nationalId;
        private List<Blob> fileContents;
        private List<String> fileContentsStrings;
        private List<String> fileNames;

        public UploadFilesToRecordsQueueable(
            List<SObject> records,
            String name,
            String eventType,
            String recordId,
            String nationalId,
            List<Blob> fileContents,
            List<String> fileContentsStrings,
            List<String> fileNames
        ) {
            this.records = records;
            this.name = name;
            this.eventType = eventType;
            this.recordId = recordId;
            this.nationalId = nationalId;
            this.fileContents = fileContents;
            this.fileContentsStrings = fileContentsStrings;
            this.fileNames = fileNames;
        }

        public void execute(QueueableContext context) {
            List<ContentVersion> contentVersions = new List<ContentVersion>();

            // Step 1: Create multiple ContentVersion records in bulk
            for (Integer i = 0; i < records.size(); i++) {
                ContentVersion cv = new ContentVersion();
                cv.Title = fileNames[i];
                cv.PathOnClient = fileNames[i];
                cv.VersionData = fileContents[i];
                cv.IsMajorVersion = true;
                contentVersions.add(cv);
            }

            //insert contentVersions;
            Database.Insert(contentVersions);

            // Step 2: Retrieve ContentDocumentIds
            Map<Id, Id> cvToCdMap = new Map<Id, Id>();
            for (ContentVersion cv : [
                SELECT Id, ContentDocumentId
                FROM ContentVersion
                WHERE Id IN :contentVersions
            ]) {
                cvToCdMap.put(cv.Id, cv.ContentDocumentId);
            }

            // Step 3: Create ContentDocumentLinks in bulk
            List<ContentDocumentLink> contentDocumentLinks = new List<ContentDocumentLink>();
            for (Integer i = 0; i < records.size(); i++) {
                ContentDocumentLink cdl = new ContentDocumentLink();
                cdl.ContentDocumentId = cvToCdMap.get(contentVersions[i].Id);
                cdl.LinkedEntityId = records[i].Id;
                cdl.ShareType = 'V';
                cdl.Visibility = 'AllUsers';
                contentDocumentLinks.add(cdl);
            }

            //insert contentDocumentLinks;
            Database.Insert(contentDocumentLinks);
            if (!Test.isRunningTest()) {
                System.enqueueJob(
                    new UploadXmlFilesQueueable(
                        records,
                        name,
                        eventType,
                        recordId,
                        nationalId,
                        fileContentsStrings,
                        fileNames
                    )
                );
            }
        }
    }

    public class UploadXmlFilesQueueable implements Queueable, Database.AllowsCallouts {
        // Apex limits each transaction to 100 callouts. send_mislak_event
        // does one callout per file, so we cap a single Queueable run at
        // CALLOUT_CHUNK_SIZE files and chain another instance with the
        // remainder. 80 leaves headroom for any incidental callouts (e.g.
        // a feedback retry) inside the same transaction.
        private final Integer CALLOUT_CHUNK_SIZE = 80;

        private List<Load_Identifier__c> loadIdentifiers;
        private String name;
        private String recordId;
        private String nationalId;
        private String eventType;
        private List<String> xmlStrings;
        private List<String> fileNames;

        public UploadXmlFilesQueueable(
            List<Load_Identifier__c> loadIdentifiers,
            String name,
            String eventType,
            String recordId,
            String nationalId,
            List<String> xmlStrings,
            List<String> fileNames
        ) {
            this.loadIdentifiers = loadIdentifiers;
            this.name = name;
            this.eventType = eventType;
            this.recordId = recordId;
            this.nationalId = nationalId;
            this.xmlStrings = xmlStrings;
            this.fileNames = fileNames;
        }

        public void execute(QueueableContext context) {
            Http http = new Http();
            String url = 'callout:ProFin__Mislaka_API_Getaway/send_mislak_event';

            // Process at most CALLOUT_CHUNK_SIZE files in this transaction.
            Integer endIdx = Math.min(
                loadIdentifiers.size(),
                CALLOUT_CHUNK_SIZE
            );
            // Track per-LID failures so we can mark them after the loop
            // instead of swallowing exceptions silently.
            Map<Id, String> failuresByLid = new Map<Id, String>();
            Integer successCount = 0;
            for (Integer i = 0; i < endIdx; i++) {
                try {
                    HttpRequest request = new HttpRequest();
                    request.setEndpoint(url);
                    request.setMethod('POST');

                    // Step 1: Define the boundary
                    String boundary = '----------------------------Boundary12345';

                    // Step 2: Construct the multipart body
                    String body = '';
                    body += '--' + boundary + '\r\n';
                    body += 'Content-Disposition: form-data; name="loadIdentifierId"\r\n\r\n';
                    body += loadIdentifiers[i].Id + '\r\n';

                    body += '--' + boundary + '\r\n';
                    body += 'Content-Disposition: form-data; name="name"\r\n\r\n';
                    body += name + '\r\n';

                    body += '--' + boundary + '\r\n';
                    body += 'Content-Disposition: form-data; name="event_type"\r\n\r\n';
                    body += eventType + '\r\n';

                    body += '--' + boundary + '\r\n';
                    body += 'Content-Disposition: form-data; name="recordId"\r\n\r\n';
                    body += recordId + '\r\n';

                    body += '--' + boundary + '\r\n';
                    body += 'Content-Disposition: form-data; name="nationalId"\r\n\r\n';
                    body += nationalId + '\r\n';

                    // Server reads filename as a top-level form field, not
                    // only from Content-Disposition on the file part.
                    body += '--' + boundary + '\r\n';
                    body += 'Content-Disposition: form-data; name="filename"\r\n\r\n';
                    body += fileNames[i] + '\r\n';

                    body += '--' + boundary + '\r\n';
                    body +=
                        'Content-Disposition: form-data; name="file"; filename="' +
                        fileNames[i] +
                        '"\r\n';
                    body += 'Content-Type: application/xml\r\n\r\n';
                    body += xmlStrings[i] + '\r\n';

                    body += '--' + boundary + '--\r\n';

                    // Step 3: Set headers
                    request.setHeader(
                        'Content-Type',
                        'multipart/form-data; boundary=' + boundary
                    );
                    request.setBody(body);

                    // Step 4: Send the HTTP request
                    HttpResponse response = http.send(request);
                    Integer code = response.getStatusCode();
                    if (code >= 200 && code < 300) {
                        successCount++;
                    } else {
                        String respBody = response.getBody() == null
                            ? ''
                            : response.getBody().left(200);
                        failuresByLid.put(
                            loadIdentifiers[i].Id,
                            'HTTP ' + code + ': ' + respBody
                        );
                    }
                } catch (Exception e) {
                    failuresByLid.put(
                        loadIdentifiers[i].Id,
                        e.getTypeName() + ': ' + e.getMessage()
                    );
                }
            }

            // Persist failures to the Load_Identifier so they are visible in
            // the UI / queryable, instead of silently disappearing. The
            // failure message lands in Status__c (a free-text string field).
            if (!failuresByLid.isEmpty()) {
                List<Load_Identifier__c> updates = new List<Load_Identifier__c>();
                for (Id lidId : failuresByLid.keySet()) {
                    String msg = failuresByLid.get(lidId);
                    updates.add(
                        new Load_Identifier__c(
                            Id = lidId,
                            Load_Status__c = 'Failed',
                            Status__c = msg.left(255)
                        )
                    );
                }
                Database.update(updates, false);
                System.debug(
                    'UploadXmlFilesQueueable: ' +
                        successCount +
                        ' succeeded, ' +
                        failuresByLid.size() +
                        ' failed in this chunk'
                );
                for (Id lidId : failuresByLid.keySet()) {
                    System.debug(
                        '  FAILED ' + lidId + ': ' + failuresByLid.get(lidId)
                    );
                }
            } else {
                System.debug(
                    'UploadXmlFilesQueueable: all ' +
                        successCount +
                        ' callouts in this chunk succeeded'
                );
            }

            // If more files remain beyond this chunk, chain another
            // Queueable instance to handle them — that one gets a fresh
            // 100-callout budget, etc. Tests skip the chain to avoid
            // depth limits.
            if (loadIdentifiers.size() > endIdx && !Test.isRunningTest()) {
                List<Load_Identifier__c> nextLoads = new List<Load_Identifier__c>();
                List<String> nextXml = new List<String>();
                List<String> nextNames = new List<String>();
                for (Integer j = endIdx; j < loadIdentifiers.size(); j++) {
                    nextLoads.add(loadIdentifiers[j]);
                    nextXml.add(xmlStrings[j]);
                    nextNames.add(fileNames[j]);
                }
                System.enqueueJob(
                    new UploadXmlFilesQueueable(
                        nextLoads,
                        name,
                        eventType,
                        recordId,
                        nationalId,
                        nextXml,
                        nextNames
                    )
                );
            }
        }
    }
}