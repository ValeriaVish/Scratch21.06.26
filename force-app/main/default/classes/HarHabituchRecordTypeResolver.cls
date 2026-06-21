public class HarHabituchRecordTypeResolver {
    private static final Map<String, Set<String>> CATEGORY_MAP = new Map<String, Set<String>>{
        'Long_Term_Care_Insurance' => new Set<String>{
            'סיעודי רובד מורחב - זכאות מרגע מיצוי הזכויות ברובד הבסיס',
            'השתלות',
            'אחר',
            'ניתוחים משלים שב"ן',
            'סיעודי עד 3 חודשים',
            'כתב שירות ניהול רפואי אישי',
            'תרופות - בסיס',
            'ניתוחים עם פיצוי על פנייה לציבורי/שב"ן',
            'כתב שירות רפואה משלימה',
            'ייעוץ ובדיקות',
            'ניתוחים בחו"ל',
            'סיעודי - המתנה של 37-60 חודשים',
            'תרופות - הרחבה'
        },
        'Life_Insurance' => new Set<String>{
            'אבדן כושר עבודה שחרור',
            'ביטוח חיים משולב בחיסכון',
            'ביטוח חיים למקרה מוות',
            'ביטוח חיים חיסכון טהור',
            'אבדן כושר עבודה שחרור ופיצוי',
            'מוות מתאונה',
            'נכויות'
        },
        'Loss_of_Working_Capacity' => new Set<String>{
            'אבדן כושר עבודה שחרור',
            'אבדן כושר עבודה שחרור ופיצוי',
            'נכויות',
            'ביטוח חיים למקרה מוות'
        },
        'Health' => new Set<String>{
            'מחלות קשות',
            'תרופות - בסיס',
            'טיפולים וטכנולוגיות מתקדמות ואביזרים רפואיים',
            'ניתוחים אחידה',
            'תרופות - הרחבה',
            'כתב שירות אבחון מהיר',
            'כתב שירות רפואה משלימה',
            'כתב שירות אחר',
            'השתלות',
            'תרופות מחוץ לסל-אחידה',
            'תרופות - בסיס + הרחבה',
            'אחר',
            'ניתוחים עם השתתפות עצמית',
            'שיניים',
            'ניתוחים עם פיצוי על פנייה לציבורי/שב"ן',
            'תאונות אישיות',
            'ייעוץ, אבחון רפואי ובדיקות',
            'אמבולטורי אחר',
            'ייעוץ ובדיקות',
            'חבילת כיסויים',
            'ניתוחים - אחר',
            'נספח טיפולים מחליפי ניתוח '
        },
        'Service_Letters' => new Set<String>{
            'כתב שירות אבחון מהיר',
            'כתב שירות רפואה משלימה'
        },
        'Business' => new Set<String>{ 'מקיף לבית עסק' }
    };

    private static final Set<String> VEHICLE_SET = new Set<String>{
        'רכב חובה',
        'ביטוח מקיף',
        'ביטוח צד ג'
    };

    private static final Set<String> HOME_SET = new Set<String>{
        'ביטוח מבנה ותכולה',
        'ביטוח מבנה',
        'ביטוח תכולה'
    };

    public static Id resolvePolicyRecordType(
        List<HarHabituchWrapper.Covers> covers,
        Boolean isElementary
    ) {
        if (covers == null || covers.isEmpty()) {
            return isElementary
                ? getRtId('Policy', isElementary)
                : getRtId('Health', isElementary);
        }

        Set<String> branches = new Set<String>();

        for (HarHabituchWrapper.Covers c : covers) {
            if (c.SECONDARY_BRANCH != null) {
                branches.add(c.SECONDARY_BRANCH);
            }
        }

        String first = covers[0].SECONDARY_BRANCH.trim();

        // ===== 1) VEHICLE LOGIC =====
        if (VEHICLE_SET.contains(first)) {
            return getVehicleRecordType(branches);
        }

        // ===== 2) HOME LOGIC =====
        if (HOME_SET.contains(first)) {
            return getHomeRecordType(branches);
        }

        // ===== 3) GENERIC CATEGORY MATCHING =====
        for (String devName : CATEGORY_MAP.keySet()) {
            if (CATEGORY_MAP.get(devName).contains(first)) {
                return getRtId(devName, isElementary);
            }
        }
        return isElementary
            ? getRtId('Policy', isElementary)
            : getRtId('Health', isElementary);
    }

    private static Id getVehicleRecordType(Set<String> covers) {
        Boolean hasMandatory = covers.contains('רכב חובה');
        Boolean hasComprehensive = covers.contains('ביטוח מקיף');
        Boolean hasThirdParty = covers.contains('ביטוח צד ג');

        if (hasMandatory && !hasComprehensive && !hasThirdParty)
            return getRtId('Mandatory_Only', true);

        if (hasComprehensive && !hasMandatory && !hasThirdParty)
            return getRtId('Comprehensive_Only', true);

        if (hasThirdParty && !hasMandatory && !hasComprehensive)
            return getRtId('Third_Party_Only', true);

        if (hasMandatory && hasComprehensive)
            return getRtId('Mandatory_and_Comprehensive', true);

        if (hasMandatory && hasThirdParty)
            return getRtId('Mandatory_and_Third_Party', true);

        return getRtId('Policy', true);
    }

    // === HELPER: HOME RECORD TYPES ===
    private static Id getHomeRecordType(Set<String> covers) {
        if (covers.contains('ביטוח מבנה ותכולה'))
            return getRtId('Structure_and_Contents', true);

        if (covers.contains('ביטוח מבנה'))
            return getRtId('Structure_Only', true);

        if (covers.contains('ביטוח תכולה'))
            return getRtId('Contents_Only', true);

        return getRtId('Policy', true);
    }

    // === HELPER: GET RT ID ===
    private static Id getRtId(String devName, Boolean isElementary) {
        RecordTypeInfo info;
        if (isElementary) {
            info = Schema.SObjectType.Elementary_Policy__c
                .getRecordTypeInfosByDeveloperName()
                .get(devName);
        } else {
            info = Schema.SObjectType.Life_Policy__c
                .getRecordTypeInfosByDeveloperName()
                .get(devName);
        }

        if (info == null) {
            System.Debug('Record type not found: ' + devName);
            return null;
        }

        return info.getRecordTypeId();
    }
}