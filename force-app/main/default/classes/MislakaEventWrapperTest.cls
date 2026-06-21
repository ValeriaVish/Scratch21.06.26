@isTest
public class MislakaEventWrapperTest {
    @isTest
    public static void testMislakaEventWrapper() {
        Test.startTest();
        // Create an instance of the main wrapper
        MislakaEventWrapper.main mainObj = new MislakaEventWrapper.main();
        mainObj.KoteretKovetz = new MislakaEventWrapper.KoteretKovetz();
        mainObj.GufHamimshak = new MislakaEventWrapper.GufHamimshak();
        mainObj.reshumatSgira = new MislakaEventWrapper.ReshumatSgira();

        // Populate KoteretKovetz
        mainObj.KoteretKovetz.SUG_MIMSHAK = 'Test';
        mainObj.KoteretKovetz.MISPAR_GIRSAT_XML = '1.0';
        mainObj.KoteretKovetz.TAARICH_BITZUA = '2025-01-01';
        mainObj.KoteretKovetz.KOD_SVIVAT_AVODA = '001';
        mainObj.KoteretKovetz.MISPAR_HAKOVETZ = '12345';
        mainObj.KoteretKovetz.MISPAR_SIDURI = '56789';

        // Populate NetuneiGoremSholech
        mainObj.KoteretKovetz.NetuneiGoremSholech = new MislakaEventWrapper.NetuneiGoremSholech();
        mainObj.KoteretKovetz.NetuneiGoremSholech.KOD_SHOLECH = 'A1';
        mainObj.KoteretKovetz.NetuneiGoremSholech.SUG_MEZAHE_SHOLECH = 'Type1';
        mainObj.KoteretKovetz.NetuneiGoremSholech.MISPAR_ZIHUI_SHOLECH = '987654321';
        mainObj.KoteretKovetz.NetuneiGoremSholech.SHEM_GOREM_SHOLECH = 'Sender Name';

        // Populate NetuneiGoremNimaan
        mainObj.KoteretKovetz.NetuneiGoremNimaan = new MislakaEventWrapper.NetuneiGoremNimaan();
        mainObj.KoteretKovetz.NetuneiGoremNimaan.KOD_NIMAAN = 'B2';
        mainObj.KoteretKovetz.NetuneiGoremNimaan.SUG_MEZAHE_NIMAAN = 'Type2';

        // Populate GufHamimshak
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka = new MislakaEventWrapper.YeshutGoremPoneLemislaka();
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.SUG_PONE = 'Caller Type';
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.SUG_KOD_MEZAHE_PONE = 'Code1';
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.MISPAR_MEZAHE_PONE = '54321';

        // Populate YeshutLakoachMeidaBsisi
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi = new MislakaEventWrapper.YeshutLakoachMeidaBsisi();
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_LAKOACH = 'Client Type';
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.SUG_MEZAHE_LAKOACH = '12345';

        // Populate Eirua
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua = new MislakaEventWrapper.Eirua();
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua = new MislakaEventWrapper.KodEirua();
        mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_EIRUA = 'Event123';

        // Populate ReshumatSgira
        mainObj.reshumatSgira.MISPAR_YESHUYUT_LAKOACH_BAKOVETZ = '123';
        mainObj.reshumatSgira.MISPAR_BAKASHOT = '10';

        // Assertions
        System.assertEquals((mainObj.KoteretKovetz == null), false);
        System.assertEquals('Test', mainObj.KoteretKovetz.SUG_MIMSHAK);
        System.assertEquals(
            'Event123',
            mainObj.GufHamimshak.YeshutGoremPoneLemislaka.YeshutLakoachMeidaBsisi.Eirua.KodEirua.KOD_EIRUA
        );
        Test.stopTest();
    }
}