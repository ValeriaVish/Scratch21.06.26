/* eslint-disable @lwc/lwc/no-async-operation */
import { LightningElement, api, track } from 'lwc';
import labelError from '@salesforce/label/c.Error';
import labelSuccess from '@salesforce/label/c.Success_Notification';
import pollCalculateJob from '@salesforce/apex/ElementaryCalculatorController.pollCalculateJob';
import submitCalculateJob from '@salesforce/apex/ElementaryCalculatorController.submitCalculateJob';
import carNumberDetails from '@salesforce/apex/ElementaryCalculatorController.carNumberDetails';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import Id from '@salesforce/user/Id';

export default class NewElementaryProductForm extends LightningElement {
    @api recordId;
    @track userId = Id;
    @track directionClass = 'ltr'; // Default is LTR
    @track activeSections = [];
    @track openModal = true;
    @track isCalcLoading = false;
    @track decoratedFields = [];
    @track isIframeModalOpen = false;
    @track iframeUrl;
    @track yearOptions = [];
    @track modelOptions = [];
    @track manufactureOptions = [];
    @track driversSelection = 'all';
    @track currentJobId;
    @track insuranceStartDate;
    @track insuranceEndDate;
    @track invalidFields = new Set(); // keys that failed
    @track invalidReasons = {};

    // === ברירת מחדל של הטופס ===
    @track formData = {
        vehicleNumber: null,
        insuranceStartDate: this.insuranceStartDate,
        collective: null,
        subCollective: null,
        companyId: 170,
        businessUnitId: 170,
        vehicleManufactureYear: null,
        vehicleModel: null,
        description: null,
        gearType: null,
        onRoadDate: null,
        fcw: null,
        ldw: null,
        esp: null,
        airBags: null,
        isValidate: { value: false },
        yearAgo: 1,
        twoYearsAgo: 1,
        threeYearsAgo: 1,
        claimsLastYear: 0,
        claimsLastTwoYears: 0,
        claimsLastThreeYears: 0,
        driversNumber: 0,
        youngDriverBirthDate: null,
        primaryDriverBirthDate: null,
        thirdDriverBirthDate: null,
        drivesOnSaturday: 1,
        youngDriverGender: 1,
        suspensionsLastThreeYears: 0,
        bodyDamagesLastThreeYears: 0,
        primaryDriverLicenseYears: 3,
        youngDriverLicenseYears: 3,
        thirdDriverLicenseYears: 3,
        isMarried: 0,
        youngOrNewCarOwner: 0,
        city: 8026,
        zipCode: 7175416,
        isCompanyCar: 0,
        carOwnership: 1,
        poweredByGas: 0,
        automaticEstablishment: 0,
        newForOld: 0,
        requestedBranches: 4,
        accessoriesValue: 0,
        deductibleInCase: 1,
        migdalReducedDeductibles: 1,
        firstName: null,
        lastName: null,
        phone: null,
        personalId: null,
        postalCode: null,
        email: null,
        kilometerPerYear: 15000,
        insuranceEndDate: this.insuranceEndDate,
        primaryDriverLicenseStartDate: null,
        youngDriverLicenseStartDate: null,
        thirdDriverLicenseStartDate: null,
        primaryDriverAge: 24,
        youngDriverAge: 24,
        thirdDriverAge: 24,
        youngIsNewDriver: false,
        insuranceSequence: 3,
        isPrivate: 1,
        selectedYear: null,
        selectedModel: null,
        selectedManufacture: null,
        yearAgoClaims: 0,
        twoYearsAgoClaims: 0,
        threeYearsAgoClaims: 0
    };

    // // === options ===
    @track searchByOptions = [
        {
            label: !this.isHebrew ? 'Car Number' : 'מספר רכב',
            value: 'carNumber'
        },
        { label: !this.isHebrew ? 'VIN' : 'יצרן ודגם', value: 'vin' },
        {
            label: !this.isHebrew ? 'Model' : 'קוד דגם ושנת ייצור',
            value: 'model'
        }
    ];

    @track genderNumericOptions = [
        { label: !this.isHebrew ? 'Male' : 'זכר', value: 1 },
        { label: !this.isHebrew ? 'Female' : 'נקבה', value: 2 }
    ];

    @track yesNoNumericOptions = [
        { label: !this.isHebrew ? 'Yes' : 'כן', value: 1 },
        { label: !this.isHebrew ? 'No' : 'לא', value: 0 }
    ];

    @track ownershipOptions = [
        { label: !this.isHebrew ? 'Private Owner' : 'בעלות פרטית', value: 0 },
        // { label: 'Company / Leasing', value: 2 },
        { label: !this.isHebrew ? 'Other' : 'אחר', value: 1 }
    ];

    // ====== Plans (insurance sequence) ======
    @track PLANS = {
        COMPREHENSIVE: 'comp', // חובה + מקיף
        THIRD_PARTY: 'tp' // חובה + צד ג'
    };

    // שדות שצריך להסתיר לפי מסלול
    @track HIDE_FIELDS_BY_PLAN = {
        comp: [
            // במסלול מקיף נסתיר שדות שלא רלוונטיים
            'claimsLastYear',
            'claimsLastTwoYears',
            'claimsLastThreeYears'
        ],
        tp: [
            // במסלול צד ג׳ נסתיר שדות של מקיף
            'accessoriesValue',
            'deductibleInCase',
            'migdalReducedDeductibles',
            'newForOld',
            'poweredByGas'
        ]
    };

    // מיפוי למס׳ לשרת
    @track PLAN_TO_SEQUENCE = {
        comp: 1,
        tp: 2
    };

    // אפשרויות מספר נהגים
    @track driverCountOptions = [
        { label: !this.isHebrew ? 'All' : 'כל נהג', value: 'all' },
        { label: !this.isHebrew ? 'Named Driver' : 'נהג נקוב', value: 'one' },
        {
            label: !this.isHebrew ? '2 Named Drivers' : '2 נהגים נקובים',
            value: 'two'
        },
        {
            label: !this.isHebrew ? '3 Named Drivers' : '3 נהגים נקובים',
            value: 'three'
        }
    ];

    // === אפשרויות למסלול ביטוח ===
    @track planOptions = [
        {
            label: !this.isHebrew
                ? 'Comprehensive Insurance (Compulsory + Comprehensive)'
                : 'ביטוח מקיף (חובה + מקיף)',
            value: this.PLANS.COMPREHENSIVE
        },
        {
            label: !this.isHebrew
                ? 'Third-Party Insurance (Compulsory + Third-Party)'
                : "ביטוח צד ג' (חובה + צד ג')",
            value: this.PLANS.THIRD_PARTY
        }
    ];

    // קבוצות (כותרת + מפתחות השדות בכל קבוצה)
    @track GROUPS = [
        {
            title: !this.isHebrew ? 'Insurance Details' : 'פרטי הביטוח',
            keys: [
                'insuranceStartDate',
                'insuranceEndDate',
                'insuranceSequence'
            ]
        },
        {
            title: !this.isHebrew ? 'Car Details' : 'פרטי הרכב',
            keys: [
                'vehicleNumber',
                'selectedManufacture',
                'selectedYear',
                'selectedModel',
                'companyId',
                'businessUnitId',
                'vehicleManufactureYear',
                'vehicleModel',
                'onRoadDate',
                'gearType',
                'fcw',
                'ldw',
                'esp',
                'airBags',
                'description'
            ]
        },
        {
            title: !this.isHebrew ? 'Other' : 'שונות',
            keys: [
                'carOwnership',
                'kilometerPerYear',
                'isCompanyCar',
                'isPrivate',
                'drivesOnSaturday'
            ]
        },
        {
            title: !this.isHebrew ? 'Drivers' : 'פרטי הנהגים',
            keys: [
                'driversNumber',
                'primaryDriverBirthDate',
                'youngDriverBirthDate',
                'thirdDriverBirthDate',
                'primaryDriverAge',
                'youngDriverAge',
                'thirdDriverAge',
                'primaryDriverLicenseStartDate',
                'youngDriverLicenseStartDate',
                'thirdDriverLicenseStartDate',
                'primaryDriverLicenseYears',
                'youngDriverLicenseYears',
                'thirdDriverLicenseYears',
                'isMarried',
                'youngOrNewCarOwner',
                'youngDriverGender',
                'youngIsNewDriver'
            ]
        },
        {
            title: !this.isHebrew ? 'Insurance History' : 'עבר ביטוחי',
            keys: [
                'yearAgo',
                'twoYearsAgo',
                'threeYearsAgo',
                'claimsLastYear',
                'claimsLastTwoYears',
                'claimsLastThreeYears',
                'yearAgoClaims',
                'twoYearsAgoClaims',
                'threeYearsAgoClaims',
                'suspensionsLastThreeYears',
                'bodyDamagesLastThreeYears',
                'migdalReducedDeductibles',
                'deductibleInCase',
                'automaticEstablishment',
                'newForOld'
            ]
        },
        {
            title: !this.isHebrew ? 'Insured Details' : 'פרטי המבוטח',
            keys: [
                'city',
                'zipCode',
                'postalCode',
                'requestedBranches',
                'accessoriesValue',
                'email',
                'phone',
                'firstName',
                'lastName',
                'personalId'
            ]
        }
    ];

    // === לוגיקה להצגת שדות ===
    @track MODES = { carNumber: 'carNumber', model: 'model', vin: 'vin' };

    @track FIELDS_BY_MODE = {
        carNumber: ['vehicleNumber'],
        model: ['selectedManufacture', 'selectedYear', 'selectedModel'],
        vin: ['description']
    };

    connectedCallback() {
        this.setDirectionBasedOnLang();
        this.setInitiateFormData();
    }

    get currentPlan() {
        if (this.formData?.insurancePlan) return this.formData.insurancePlan;
        return this.formData?.insuranceSequence === 2
            ? this.PLANS.THIRD_PARTY
            : this.PLANS.COMPREHENSIVE;
    }

    get _allKeys() {
        return (this.fieldsMeta || []).map((f) => f.key);
    }

    get _groupedKeys() {
        return [...new Set(Object.values(this.FIELDS_BY_MODE).flat())];
    }

    get alwaysKeys() {
        const grouped = new Set(this._groupedKeys);
        return this._allKeys.filter((k) => !grouped.has(k));
    }

    get currentMode() {
        return this.formData?.searchModelDescriptionBy || this.MODES.carNumber;
    }

    get visibleKeys() {
        const all = new Set([
            ...this.alwaysKeys,
            ...(this.FIELDS_BY_MODE[this.currentMode] || [])
        ]);

        const toHide = new Set(
            this.HIDE_FIELDS_BY_PLAN[this.currentPlan] || []
        );
        return [...all].filter((k) => !toHide.has(k));
    }

    get visibleDecoratedFields() {
        const keys = new Set(this.visibleKeys);
        return (this.fieldsMetaDecorated || [])
            .filter((f) => keys.has(f.key) && f.showInForm !== false)
            .map((f) => {
                let raw = this.formData?.[f.key];
                const checked = f.isCheckbox
                    ? f.numericBoolean
                        ? raw === 1
                        : raw === true
                    : undefined;
                return { ...f, value: raw, checked };
            });
    }

    get isAllDrivers() {
        return this.driversSelection === 'all';
    }
    get isOneDriver() {
        return this.driversSelection === 'one';
    }
    get isTwoDrivers() {
        return this.driversSelection === 'two';
    }
    get isThreeDrivers() {
        return this.driversSelection === 'three';
    }

    get isHebrew() {
        const userLang = document.documentElement.getAttribute('lang') || 'en';
        return ['ar', 'he'].includes(userLang.substring(0, 2));
    }

    // === מטא שדות ===
    get fieldsMeta() {
        return [
            // Contact details
            {
                key: 'firstName',
                label: !this.isHebrew ? 'First Name' : 'שם פרטי',
                kind: 'text',
                showInForm: true,
                required: false
            },
            {
                key: 'lastName',
                label: !this.isHebrew ? 'Last Name' : 'שם משפחה',
                kind: 'text',
                showInForm: true,
                required: false
            },
            {
                key: 'personalId',
                label: !this.isHebrew ? 'Personal ID' : 'תעודת זהות',
                kind: 'text',
                showInForm: true,
                required: false
            },
            {
                key: 'phone',
                label: !this.isHebrew ? 'Phone' : 'טלפון',
                kind: 'tel',
                showInForm: true,
                required: false
            },
            {
                key: 'email',
                label: !this.isHebrew ? 'Email' : 'דוא״ל',
                kind: 'email',
                showInForm: true,
                required: false
            },

            // Search & dates
            // { key: 'searchModelDescriptionBy', label: 'Search By',       kind: 'combobox', options: this.searchByOptions },
            {
                key: 'vehicleNumber',
                label: !this.isHebrew ? 'Vehicle Number' : 'מספר רכב',
                kind: 'text',
                showInForm: true,
                required: true,
                advancedValidation: (val) => this.isValidIsraeliCarNumber(val),
                advancedValidationErrorMessage: this.isHebrew
                    ? 'שדה שנת ייצור רכב חייב להיות שנה בת 4 ספרות, בין השנים 1980 לשנה הנוכחית'
                    : 'Manufacture Year must be a 4-digit year between 1980 until current year'
            },
            {
                key: 'insuranceStartDate',
                label: !this.isHebrew ? 'Insurance Start' : 'תחילת ביטוח',
                kind: 'date',
                required: true,
                showInForm: true,
                advancedValidation: (val) => this.isFutureDate(val),
                advancedValidationErrorMessage: this.isHebrew
                    ? 'שדה תחילת ביטוח חייב להיות תאריך תקין ועתידי'
                    : 'Insurance Start date must be valid date and in future'
            },
            {
                key: 'insuranceEndDate',
                label: !this.isHebrew ? 'Insurance End' : 'סיום ביטוח',
                kind: 'date',
                showInForm: true,
                required: true,
                advancedValidation: (val) => this.isFutureDate(val),
                advancedValidationErrorMessage: this.isHebrew
                    ? 'שדה סיום ביטוח חייב להיות תאריך תקין ועתידי'
                    : 'Insurance End date must be valid date and in future'
            },

            // Car or Manufacture data
            {
                key: 'companyId',
                label: !this.isHebrew ? 'Company ID' : 'מזהה חברה',
                kind: 'number',
                showInForm: false,
                required: true
            },
            {
                key: 'businessUnitId',
                label: !this.isHebrew ? 'Business Unit ID' : 'מזהה יחידה עסקית',
                kind: 'number',
                showInForm: false,
                required: true
            },
            {
                key: 'vehicleManufactureYear',
                label: !this.isHebrew
                    ? 'Vehicle Manufacture Year'
                    : 'שנת ייצור רכב',
                kind: 'text',
                required: true,
                showInForm: true,
                advancedValidation: (val) => this.isValidYear(val),
                advancedValidationErrorMessage: this.isHebrew
                    ? 'שדה שנת ייצור רכב חייב להיות שנה בת 4 ספרות, בין השנים 1980 לשנה הנוכחית'
                    : 'Manufacture Year must be a 4-digit year between 1980 until current year'
            },
            {
                key: 'vehicleModel',
                label: !this.isHebrew ? 'Vehicle Model' : 'דגם רכב',
                kind: 'text',
                required: true,
                showInForm: true
            },
            {
                key: 'description',
                label: !this.isHebrew ? 'Description' : 'תיאור',
                kind: 'text',
                showInForm: false,
                required: false
            },
            {
                key: 'gearType',
                label: !this.isHebrew ? 'Gear Type' : 'תיבת הילוכים',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'onRoadDate',
                label: !this.isHebrew ? 'On Road Date' : 'תאריך עלייה לכביש',
                kind: 'date',
                showInForm: true,
                required: false
            },
            {
                key: 'fcw',
                label: !this.isHebrew ? 'FCW' : 'FCW',
                kind: 'checkbox',
                numericBoolean: true,
                required: true,
                showInForm: true
            },
            {
                key: 'ldw',
                label: !this.isHebrew ? 'LDW' : 'LDW',
                kind: 'checkbox',
                numericBoolean: true,
                required: true,
                showInForm: true
            },
            {
                key: 'esp',
                label: !this.isHebrew ? 'ESP' : 'ESP',
                kind: 'checkbox',
                numericBoolean: true,
                required: true,
                showInForm: true
            },
            {
                key: 'isValidate',
                label: !this.isHebrew ? 'Validate' : 'מאומת',
                kind: 'checkbox',
                showInForm: false,
                required: false
            },
            {
                key: 'airBags',
                label: !this.isHebrew ? 'Air Bags' : 'כריות אוויר',
                kind: 'number',
                required: true,
                showInForm: true
            },

            // Driver counts & claims
            {
                key: 'driversNumber',
                label: !this.isHebrew ? 'Drivers Number' : 'מספר נהגים',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'yearAgo',
                label: !this.isHebrew
                    ? 'Year Ago (accidents)'
                    : 'לפני שנה (תאונות)',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'twoYearsAgo',
                label: !this.isHebrew ? 'Two Years Ago' : 'לפני שנתיים',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'threeYearsAgo',
                label: !this.isHebrew ? 'Three Years Ago' : 'לפני שלוש שנים',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'claimsLastYear',
                label: !this.isHebrew
                    ? 'Claims Last Year'
                    : 'תביעות שנה אחרונה',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'claimsLastTwoYears',
                label: !this.isHebrew
                    ? 'Claims Last Two Years'
                    : 'תביעות בשנתיים אחרונות',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'claimsLastThreeYears',
                label: !this.isHebrew
                    ? 'Claims Last Three Years'
                    : 'תביעות בשלוש שנים אחרונות',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'yearAgoClaims',
                label: !this.isHebrew ? 'Year Ago Claims' : 'תביעות לפני שנה',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'twoYearsAgoClaims',
                label: !this.isHebrew
                    ? 'Two Years Ago Claims'
                    : 'תביעות לפני שנתיים',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'threeYearsAgoClaims',
                label: !this.isHebrew
                    ? 'Three Years Ago Claims'
                    : 'תביעות לפני שלוש שנים',
                kind: 'number',
                showInForm: true,
                required: false
            },

            // Birthdates
            {
                key: 'primaryDriverBirthDate',
                label: !this.isHebrew
                    ? 'Primary Driver Birth'
                    : 'ת. לידה נהג ראשי',
                kind: 'date',
                required: true,
                showInForm: true
            },
            {
                key: 'youngDriverBirthDate',
                label: !this.isHebrew
                    ? 'Young Driver Birth'
                    : 'ת. לידה נהג צעיר',
                kind: 'date',
                required: true,
                showInForm: true
            },
            {
                key: 'thirdDriverBirthDate',
                label: !this.isHebrew
                    ? 'Third Driver Birth'
                    : 'ת. לידה נהג שלישי',
                kind: 'date',
                required: true,
                showInForm: true
            },

            // License dates & years
            {
                key: 'primaryDriverLicenseStartDate',
                label: !this.isHebrew
                    ? 'Primary License Start'
                    : 'תחילת רישיון נהג ראשי',
                kind: 'date',
                showInForm: true,
                required: false
            },
            {
                key: 'youngDriverLicenseStartDate',
                label: !this.isHebrew
                    ? 'Young License Start'
                    : 'תחילת רישיון נהג צעיר',
                kind: 'date',
                showInForm: true,
                required: false
            },
            {
                key: 'thirdDriverLicenseStartDate',
                label: !this.isHebrew
                    ? 'Third License Start'
                    : 'תחילת רישיון נהג שלישי',
                kind: 'date',
                showInForm: true,
                required: false
            },
            {
                key: 'primaryDriverLicenseYears',
                label: !this.isHebrew
                    ? 'Primary License Years'
                    : 'שנות רישיון נהג ראשי',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'youngDriverLicenseYears',
                label: !this.isHebrew
                    ? 'Young License Years'
                    : 'שנות רישיון נהג צעיר',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'thirdDriverLicenseYears',
                label: !this.isHebrew
                    ? 'Third License Years'
                    : 'שנות רישיון נהג שלישי',
                kind: 'number',
                required: true,
                showInForm: true
            },

            // Ages
            {
                key: 'primaryDriverAge',
                label: !this.isHebrew ? 'Primary Driver Age' : 'גיל נהג ראשי',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'youngDriverAge',
                label: !this.isHebrew ? 'Young Driver Age' : 'גיל נהג צעיר',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'thirdDriverAge',
                label: !this.isHebrew ? 'Third Driver Age' : 'גיל נהג שלישי',
                kind: 'number',
                showInForm: true,
                required: false
            },

            // Checkboxes (חלקם 0/1)
            {
                key: 'drivesOnSaturday',
                label: !this.isHebrew ? 'Drives on Saturday' : 'נוסע בשבת',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'isMarried',
                label: !this.isHebrew ? 'Married' : 'נשוי',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'isCompanyCar',
                label: !this.isHebrew ? 'Company Car' : 'רכב חברה',
                kind: 'checkbox',
                numericBoolean: true,
                required: true,
                showInForm: true
            },
            {
                key: 'poweredByGas',
                label: !this.isHebrew ? 'Powered by Gas' : 'מונע בגז',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'automaticEstablishment',
                label: !this.isHebrew
                    ? 'Automatic Establishment'
                    : 'הקמה אוטומטית',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'newForOld',
                label: !this.isHebrew ? 'New for Old' : 'חדש תמורת ישן',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'deductibleInCase',
                label: !this.isHebrew
                    ? 'Deductible In Case'
                    : 'השתתפות עצמית במקרה',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'migdalReducedDeductibles',
                label: !this.isHebrew
                    ? 'Reduced Deductibles'
                    : 'השתתפות עצמית מופחתת',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'youngOrNewCarOwner',
                label: !this.isHebrew
                    ? 'Young/New Car Owner'
                    : 'בעלים צעיר/חדש',
                kind: 'checkbox',
                numericBoolean: true,
                showInForm: true,
                required: false
            },
            {
                key: 'youngIsNewDriver',
                label: !this.isHebrew
                    ? 'Young is New Driver'
                    : 'נהג חדש הוא צעיר',
                kind: 'checkbox',
                showInForm: true,
                required: false
            },

            // Picklists
            {
                key: 'youngDriverGender',
                label: !this.isHebrew ? 'Young Driver Gender' : 'מגדר נהג צעיר',
                kind: 'combobox',
                options: this.genderNumericOptions,
                required: true,
                showInForm: true
            },
            {
                key: 'carOwnership',
                label: !this.isHebrew ? 'Car Ownership' : 'בעלות רכב',
                kind: 'combobox',
                options: this.ownershipOptions,
                showInForm: true,
                required: false
            },
            {
                key: 'isPrivate',
                label: !this.isHebrew ? 'Private Use' : 'שימוש פרטי',
                kind: 'combobox',
                options: this.yesNoNumericOptions,
                showInForm: true,
                required: false
            },

            // Location & misc
            {
                key: 'city',
                label: !this.isHebrew ? 'City Code' : 'קוד עיר',
                kind: 'text',
                showInForm: true,
                required: false
            },
            {
                key: 'zipCode',
                label: !this.isHebrew ? 'ZIP Code' : 'מיקוד',
                kind: 'text',
                required: true,
                showInForm: true
            },
            {
                key: 'postalCode',
                label: !this.isHebrew ? 'Postal Code' : 'כתובת דואר',
                kind: 'text',
                showInForm: true
            },
            {
                key: 'requestedBranches',
                label: !this.isHebrew ? 'Requested Branches' : 'סניפים מבוקשים',
                kind: 'number',
                required: true,
                showInForm: true
            },
            {
                key: 'accessoriesValue',
                label: !this.isHebrew ? 'Accessories Value' : 'ערך אביזרים',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'kilometerPerYear',
                label: !this.isHebrew ? 'Kilometers per Year' : 'ק״מ לשנה',
                kind: 'number',
                showInForm: true,
                required: false
            },
            {
                key: 'insuranceSequence',
                label: !this.isHebrew ? 'Insurance Sequence' : 'רצף ביטוחי',
                kind: 'number',
                showInForm: true,
                required: false
            },

            // Open comboboxes (להיטען חיצונית)
            {
                key: 'selectedYear',
                label: !this.isHebrew ? 'Selected Year' : 'שנה נבחרת',
                kind: 'combobox',
                options: this.yearOptions,
                showInForm: true,
                required: false
            },
            {
                key: 'selectedManufacture',
                label: !this.isHebrew ? 'Selected Manufacture' : 'יצרן נבחר',
                kind: 'combobox',
                options: this.manufactureOptions,
                showInForm: true,
                required: false
            },
            {
                key: 'selectedModel',
                label: !this.isHebrew ? 'Selected Model' : 'דגם נבחר',
                kind: 'combobox',
                options: this.modelOptions,
                showInForm: true,
                required: false
            }
        ];
    }

    get fieldsMetaDecorated() {
        return this.fieldsMeta.map((f) => ({
            ...f,
            isCombobox: f.kind === 'combobox',
            isCheckbox: f.kind === 'checkbox',
            isDate: f.kind === 'date',
            isNumber: f.kind === 'number',
            isEmail: f.kind === 'email',
            isTel: f.kind === 'tel',
            isText: f.kind === 'text',
            isVehicleNumber: f.key === 'vehicleNumber',
            isZipCode: f.key === 'zipCode'
        }));
    }

    get sections() {
        const visibleByKey = new Map(
            (this.visibleDecoratedFields || []).map((f) => [f.key, f])
        );

        return (this.GROUPS || [])
            .map((g) => ({
                title: g.title,
                fields: (g.keys || [])
                    .map((k) => visibleByKey.get(k))
                    .filter(Boolean),
                isInsuranceSection:
                    g.title === 'פרטי הביטוח' ||
                    g.title === 'Insurance Details',
                isCarSection:
                    g.title === 'פרטי הרכב' || g.title === 'Car Details',
                isDriversSection:
                    g.title === 'פרטי הנהגים' || g.title === 'Drivers'
            }))
            .filter((sec) => sec.fields.length);
    }

    // helpers || עזרים
    setInitiateFormData() {
        const today = new Date();

        // Insurance dates: start = today, end = +1 year keeping same day
        const insuranceStart = new Date(today);
        const insuranceEnd = new Date(today);
        insuranceEnd.setFullYear(insuranceEnd.getFullYear() + 1);

        // Birthdates: always 24 years old, on the 25th of current month
        const birthDate = new Date(
            today.getFullYear() - 24,
            today.getMonth(),
            25
        );

        // License start dates: always 3 years ago, on the 25th of current month
        const licenseStart = new Date(
            today.getFullYear() - 3,
            today.getMonth(),
            25
        );

        this.formData.insuranceStartDate = this.formatDateLocal(insuranceStart);
        this.formData.insuranceEndDate = this.formatDateLocal(insuranceEnd);
        this.formData.primaryDriverBirthDate = this.formatDateLocal(birthDate);
        this.formData.youngDriverBirthDate = this.formatDateLocal(birthDate);
        this.formData.thirdDriverBirthDate = this.formatDateLocal(birthDate);
        this.formData.primaryDriverLicenseStartDate =
            this.formatDateLocal(licenseStart);
        this.formData.youngDriverLicenseStartDate =
            this.formatDateLocal(licenseStart);
        this.formData.thirdDriverLicenseStartDate =
            this.formatDateLocal(licenseStart);

        this.activeSections = this.GROUPS.map((g) => g.title);
    }

    formatDateLocal(d) {
        const yyyy = d.getFullYear();
        const mm = String(d.getMonth() + 1).padStart(2, '0');
        const dd = String(d.getDate()).padStart(2, '0');
        return `${yyyy}-${mm}-${dd}`;
    }

    markFieldInvalid(key, message) {
        this.invalidFields.add(key);
        this.invalidReasons[key] = message || '';
    }

    clearFieldInvalid(key) {
        this.invalidFields.delete(key);
        delete this.invalidReasons[key];
        // Clear UI (supports multiple elements with same key)
        this.template.querySelectorAll(`[data-key="${key}"]`).forEach((el) => {
            if (el.setCustomValidity) el.setCustomValidity('');
            if (el.reportValidity) el.reportValidity();
            el.classList.remove('invalid-input');
            const wrapper = el.closest('.field-wrapper');
            if (wrapper) wrapper.classList.remove('invalid-field');
            el.removeAttribute('title');
        });
    }

    clearAllInvalid() {
        [...this.invalidFields].forEach((k) => this.clearFieldInvalid(k));
        this.invalidFields.clear();
        this.invalidReasons = {};
    }

    applyInvalidToDom(key, message) {
        const nodes = this.template.querySelectorAll(`[data-key="${key}"]`);
        nodes.forEach((el) => {
            // lightning-input supports these natively
            if (el.setCustomValidity) el.setCustomValidity(message || ' ');
            if (el.reportValidity) el.reportValidity();

            // Also add css class for consistent red border across types
            el.classList.add('invalid-input');
            const wrapper = el.closest('.field-wrapper');
            if (wrapper) wrapper.classList.add('invalid-field');

            // Hover hint
            if (message) el.setAttribute('title', message);
        });
        // Add asterisk to all attached labels (see template pattern below)
        this.template
            .querySelectorAll(`[data-label-for="${key}"]`)
            .forEach((lab) => lab.classList.add('required-asterisk'));
    }

    // מאזין לשינוי ברדיו
    handlePlanChange = (event) => {
        const nextPlan = event.detail.value;
        this.formData = {
            ...this.formData,
            insurancePlan: nextPlan, // שמור את הבחירה
            insuranceSequence: this.PLAN_TO_SEQUENCE[nextPlan] || 1 // עדכון לשרת
        };
    };

    handleSearchModeChange = (event) => {
        const nextMode = event.detail.value;
        this.formData = {
            ...this.formData,
            searchModelDescriptionBy: nextMode
        };
    };

    handleFormInputChange = (e) => {
        const key = e.target.name;
        const field = this.fieldsMeta.find((f) => f.key === key);
        let val = e.target.value;

        if (field?.kind === 'checkbox') {
            val = field.numericBoolean
                ? e.target.checked
                    ? 1
                    : 0
                : !!e.target.checked;
        } else if (field?.kind === 'number') {
            val =
                val === '' || val === null || val === undefined
                    ? null
                    : Number(val);
        }
        this.formData = { ...this.formData, [key]: val };
        if (this.invalidFields.has(key)) this.clearFieldInvalid(key);
    };

    handleDriversChange = (event) => {
        this.driversSelection = event.detail.value;

        // נעדכן גם את formData אם צריך לשמור לשרת
        let num = 0;
        if (this.driversSelection === 'one') num = 1;
        if (this.driversSelection === 'two') num = 2;
        if (this.driversSelection === 'three') num = 3;

        this.formData = {
            ...this.formData,
            driversNumber: num
        };
    };

    toSimpleDate(isoString) {
        if (!isoString) return '';
        const d = new Date(isoString);
        if (isNaN(d.getTime())) return '';
        // תיקון אזור זמן (UTC → מקומי או להישאר ב-UTC לפי הצורך)
        const year = d.getUTCFullYear();
        const month = String(d.getUTCMonth() + 1).padStart(2, '0');
        const day = String(d.getUTCDate()).padStart(2, '0');
        return `${year}-${month}-${day}`;
    }

    async handleFetchCarDetails() {
        const { vehicleNumber } = this.formData;

        if (!vehicleNumber) {
            this.showToast(
                labelError,
                'נא להזין מספר רכב לפני החיפוש',
                'error'
            );
            return null; // 👈 החזר ערך אחיד
        }

        this.isCalcLoading = true;
        try {
            const payload = { carNumber: vehicleNumber };
            const result = await carNumberDetails({ payload });
            if (!result || !result?.isFound) {
                this.showToast(
                    labelError,
                    `לא נמצאו פרטים על רכב שמספרו: ${vehicleNumber}`,
                    'erorr'
                );
                return null;
            }
            const allowedKeys = ['airBags', 'esp', 'ldw', 'fcw', 'gearType'];
            let updatedFormData = { ...this.formData };
            let keysToClear = new Set(allowedKeys);
            const onRoadDate = this.toSimpleDate(result?.moedAliyaLakvish);
            const vehicleManufactureYear = result.year
                ? String(result.year)
                : '';
            const Description = result.description
                ? String(result.description)
                : '';
            const vehicleModel = result.modelCode
                ? String(result.modelCode)
                : '';

            updatedFormData.onRoadDate = onRoadDate;
            updatedFormData.vehicleManufactureYear = vehicleManufactureYear;
            updatedFormData.description = Description;
            updatedFormData.vehicleModel = vehicleModel;
            allowedKeys.forEach((key) => {
                if (result[key] !== undefined) {
                    updatedFormData[key] = result[key];
                }
            });
            [
                'onRoadDate',
                'vehicleManufactureYear',
                'description',
                'vehicleModel'
            ].forEach((k) => keysToClear.add(k));
            this.formData = updatedFormData;
            keysToClear.forEach((key) => {
                console.log('clear fetch car key: ', key);
                if (
                    updatedFormData[key] !== undefined &&
                    this.invalidFields.has(key)
                ) {
                    this.clearFieldInvalid(key);
                }
            });
            this.showToast(labelSuccess, 'פרטי הרכב נטענו בהצלחה', 'success');
            return result; // 👈 מחזיר ערך גם בנתיב תקין
        } catch (err) {
            this.showToast(
                labelError,
                err?.body?.message || err?.message || 'שגיאה בטעינת פרטי רכב',
                'error'
            );
            return null; // 👈 כדי שיהיה consistent
        } finally {
            this.isCalcLoading = false;
        }
    }

    // Israeli car number validation basic version
    isValidIsraeliCarNumber(num) {
        // Israeli car numbers: 7 or 8 digits, can have hyphens for presentation
        if (typeof num !== 'string') return false;
        const cleaned = num.replace(/-/g, '');
        return /^\d{7,8}$/.test(cleaned);
        // For stricter validation, implement the official checksum algorithm
    }

    isValidYear(yearStr) {
        // Accept string or number, trim and parse as needed
        let y;
        if (typeof yearStr === 'number') {
            y = yearStr;
        } else if (typeof yearStr === 'string') {
            // Remove whitespace
            y = parseInt(yearStr.trim(), 10);
        } else {
            return false;
        }
        // Check for NaN (if the string did not contain a valid number)
        if (isNaN(y)) return false;

        // Must be four digits
        if (!/^\d{4}$/.test(String(y))) return false;

        const thisYear = new Date().getFullYear();
        // Valid range: 1980–(current year + 2)
        if (y < 1980 || y > thisYear + 2) return false;

        return true;
    }
    // Date must be in the future
    isFutureDate(dateStr) {
        const d = new Date(dateStr);
        if (isNaN(d.getTime())) return false;
        const now = new Date();
        // Remove time for pure date comparison
        d.setHours(0, 0, 0, 0);
        now.setHours(0, 0, 0, 0);
        return d >= now;
    }

    validateFormData() {
        const form = this.formData;
        const fieldToGroup = {};
        this.clearAllInvalid(); // reset UI first

        for (let g of this.GROUPS) {
            for (let k of g.keys) {
                fieldToGroup[k] = g.title;
            }
        }
        fieldToGroup.searchModelDescriptionBy = !this.isHebrew
            ? 'Car Details'
            : 'פרטי הרכב';
        const metaLookup = {};
        for (let m of this.fieldsMeta) {
            metaLookup[m.key] = m;
        }
        metaLookup.searchModelDescriptionBy = {
            key: 'searchModelDescriptionBy',
            label: !this.isHebrew
                ? 'Search car details by'
                : 'אתר פרטי רכב לפי',
            required: true
        };

        const missingByGroup = {};
        const advancedFailByGroup = {};

        for (let meta of Object.values(metaLookup)) {
            if (!meta.required) continue;
            const key = meta.key;
            const val = form[key];
            const groupLabel = String(fieldToGroup[key] || '');
            const fieldLabel = String(meta.label || key);
            // Check missing
            const isMissing =
                val === null ||
                val === undefined ||
                (typeof val === 'string' && val.trim() === '');
            if (isMissing) {
                if (!missingByGroup[groupLabel]) {
                    missingByGroup[groupLabel] = [];
                }
                missingByGroup[groupLabel].push(fieldLabel);
                const msg = this.isHebrew ? 'שדה חובה' : 'Required field';
                this.markFieldInvalid(key, msg);
                this.applyInvalidToDom(key, msg);
                continue;
            }
            // Advanced validation if specified
            if (typeof meta.advancedValidation === 'function') {
                if (!meta.advancedValidation(val, form, meta)) {
                    if (!advancedFailByGroup[groupLabel]) {
                        advancedFailByGroup[groupLabel] = [];
                    }
                    advancedFailByGroup[groupLabel].push(fieldLabel);
                    const msg = this.isHebrew ? 'ערך שגוי' : 'Invalid value';
                    this.markFieldInvalid(key, msg);
                    this.applyInvalidToDom(key, msg);
                }
            }
        }

        if (this.invalidFields.size > 0) {
            const firstKey = [...this.invalidFields][0];
            const firstEl = this.template.querySelector(
                `[data-key="${firstKey}"]`
            );
            if (firstEl && firstEl.scrollIntoView)
                firstEl.scrollIntoView({ behavior: 'smooth', block: 'center' });
        }

        let missingMsg = '';
        let invalidMsg = '';
        if (Object.keys(missingByGroup).length > 0) {
            missingMsg = `${this.isHebrew ? 'שדות חובה חסרים' : 'Missing required fields'}:\n`;
            for (let g in missingByGroup) {
                if (Object.prototype.hasOwnProperty.call(missingByGroup, g)) {
                    const fields = missingByGroup[g].join(', ');
                    missingMsg += `${this.isHebrew ? 'מקטע' : 'section'} - ${g}: ${fields}. \n`;
                }
            }
        }
        if (Object.keys(advancedFailByGroup).length > 0) {
            invalidMsg = `${this.isHebrew ? 'ערכים שגויים בשדות הבאים' : 'Invalid values in fields'}:\n`;
            for (let g in advancedFailByGroup) {
                if (
                    Object.prototype.hasOwnProperty.call(advancedFailByGroup, g)
                ) {
                    const fields = advancedFailByGroup[g].join(', ');
                    invalidMsg += `${this.isHebrew ? 'מקטע' : 'section'} - ${g}: ${fields}. \n`;
                }
            }
        }
        const errorMsg = [missingMsg, invalidMsg].filter(Boolean).join('\n');
        if (errorMsg) {
            this.showToast(labelError, errorMsg, 'error');
            return false;
        }

        return true;
    }

    async handleSubmitClick() {
        try {
            if (!this.validateFormData()) return;
            console.log('after the validate form !');
            this.isCalcLoading = true;
            const result = await submitCalculateJob({
                formData: this.formData,
                userId: this.userId
            });
            console.log('result calc: ', JSON.stringify(result, null, 2));
            if (result?.pending) {
                this.currentJobId = result?.job_id;
                await this.pollJob(result?.job_id);
            }
        } catch (error) {
            this.showToast(
                labelError,
                error?.body?.message ||
                    error?.message ||
                    'תקלה פנימית במחשבון - בשליחה ושאיבה',
                'error'
            );
        } finally {
            this.isCalcLoading = false;
        }
    }

    async pollJob(jobId) {
        let tries = 0,
            MAX_TRIES = 30;
        const delay = (ms) =>
            new Promise((resolve) => window.setTimeout(resolve, ms));
        let result = null;
        let lastPollResult = null;

        /* eslint-disable no-await-in-loop */
        while (tries < MAX_TRIES) {
            let pollResult = await pollCalculateJob({ jobId });
            console.log('pollResult: ', JSON.stringify(pollResult, null, 2));
            lastPollResult = pollResult;
            if (pollResult.done) {
                // Show data to user
                result = pollResult.result;
                break;
            }
            if (pollResult.isError || pollResult?.status === 'error') {
                // Show data to user
                result = false;
                break;
            }
            await delay(5000); // poll every 3s
            tries++;
        }
        if (!result) {
            this.showToast(
                labelError,
                'תקלה פנימית במחשבון - שאיבת סטטוס',
                'error'
            );
            return;
        }
        if (lastPollResult?.errors) {
            this.showToast(
                labelError,
                lastPollResult?.message || 'שגיאה מהשרת',
                'error'
            );
            return;
        }
        this.isIframeModalOpen = true;
        this.openModal = false;
        this.iframeUrl = `https://app-e32796e6.base44.app/?userId=${this.userId}`;
    }

    handleCancelClick() {
        this.openModal = false;
        this.dispatchEvent(new CustomEvent('close'));
    }

    closeIframeModal() {
        this.isIframeModalOpen = false;
        this.iframeUrl = null;
        this.dispatchEvent(new CustomEvent('close'));
    }

    setDirectionBasedOnLang() {
        const userLang = document.documentElement.getAttribute('lang');
        // Assuming languages like 'ar', 'he' (Arabic, Hebrew) should be rtl
        this.directionClass = ['ar', 'he'].includes(userLang.substring(0, 2))
            ? 'rtl'
            : 'ltr';
    }

    handleOpenZipLocator() {
        window.open('https://doar.israelpost.co.il/locatezip', '_blank');
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title || '',
                message: message || '',
                variant: variant || 'info'
            })
        );
    }
}