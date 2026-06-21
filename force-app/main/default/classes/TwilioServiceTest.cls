@IsTest
private class TwilioServiceTest {
    @IsTest
    static void toE164_israeliMobile_prependsCountryCode() {
        // 0506582131 → drop leading 0, prepend +972 → +972506582131
        System.assertEquals(
            '+972506582131',
            TwilioService.toE164('0506582131')
        );
    }

    @IsTest
    static void toE164_withSpacesAndDashes_stripped() {
        System.assertEquals(
            '+972506582131',
            TwilioService.toE164('050-658-2131')
        );
        System.assertEquals(
            '+972506582131',
            TwilioService.toE164('050 658 2131')
        );
    }

    @IsTest
    static void toE164_alreadyE164_unchanged() {
        System.assertEquals(
            '+972506582131',
            TwilioService.toE164('+972506582131')
        );
    }

    @IsTest
    static void toE164_972prefix_addsPlus() {
        System.assertEquals(
            '+972506582131',
            TwilioService.toE164('972506582131')
        );
    }

    @IsTest
    static void toE164_blank_returnsAsIs() {
        System.assertEquals('', TwilioService.toE164(''));
        System.assertEquals(null, TwilioService.toE164(null));
    }
}