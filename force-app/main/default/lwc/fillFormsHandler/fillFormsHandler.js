/* eslint-disable @lwc/lwc/no-async-operation */
/**
 * @deprecated This component has been replaced by the new Forms architecture.
 * Please use c-forms-handler instead.
 *
 * Migration Guide:
 * - Replace <c-fill-forms-handler> with <c-forms-handler>
 * - The new component uses FormsController.createFormProcess()
 * - Supports dynamic payload generation from operation snapshots
 * - Better error handling and progress tracking
 *
 * This component will be maintained for backward compatibility but will not receive new features.
 * Planned removal: Version 2.0.0
 *
 * @see formsHandler - New implementation
 * @see FormsController - New Apex controller
 */
import { LightningElement, api, track } from 'lwc';
import submitFormJob from '@salesforce/apex/FillFormsController.submitFormJob';
import pollFormsJob from '@salesforce/apex/FillFormsController.pollFormsJob';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import labelError from '@salesforce/label/c.Error';
import Id from '@salesforce/user/Id';

/**
 * @deprecated Use formsHandler component instead
 */
export default class FillFormsHandler extends LightningElement {
    @track isLoading = false;
    @track userId = Id;
    @track currentJobId;

    // New state for the flow
    @track showModeModal = false;
    @track showChannelModal = false;
    @track selectedMode; // 'front' | 'send'
    @track selectedChannel; // 'email' | 'whatsapp'
    @track pendingOperationId;

    @api
    startProcess(operationId) {
        // Called from parent LWC
        this.pendingOperationId = operationId;
        this.showModeModal = true;
    }

    handleModeCancel() {
        this.showModeModal = false;
        this.pendingOperationId = null;
    }

    handleModeSelection(event) {
        const mode = event.target.dataset.mode; // 'front' or 'send'
        this.selectedMode = mode;
        this.showModeModal = false;

        if (mode === 'front') {
            // Existing behavior: open iframe modal after job
            this.runFormsJob({ mode: 'front', channel: null });
        } else if (mode === 'send') {
            // Next step: choose channel (email / whatsapp)
            this.showChannelModal = true;
        }
    }

    handleChannelBack() {
        // Go back to first modal
        this.showChannelModal = false;
        this.showModeModal = true;
    }

    handleChannelSelection(event) {
        const channel = event.target.dataset.channel; // 'email' or 'whatsapp'
        this.selectedChannel = channel;
        this.showChannelModal = false;

        // For now: channel doesn't change backend behavior
        this.runFormsJob({ mode: 'send', channel });
    }

    async runFormsJob({ mode, channel }) {
        // TODO: Implement channel-specific logic
        console.log('channel:', channel); // for linter check
        this.isLoading = true;

        try {
            const payload = {
                policies: [
                    {
                        // TODO: m_pensionFundId is temporarily hardcoded to 1.
                        // This is a workaround pending a fix from the 2Team API team.
                        // Once resolved, this should be derived dynamically.
                        m_pensionFundId: 1,
                        BarutBituach: false,
                        CancellationPolicyNumber: null,
                        FreeLancerAllocationPercentage: 0.0,
                        PaymentMethods: -1,
                        MortgageInsuranceTypes: null,
                        LifeInsuranceDescendingSalary: 0.0,
                        LendingBankName: null,
                        LendingBankBranchNumber: null,
                        LendingBankAddress: null,
                        SingleInsured: 0,
                        InvestmentPathId: 9999,
                        TemporaryRisk: false,
                        PolicyStatusId: 1,
                        ProducerId: 1,
                        PlanType: 1,
                        AgentNumber: '2399',
                        InspectorName: null,
                        AccountNumber: 'חדש',
                        StartDate: '2025-11-01T00:00:00+02:00',
                        TaarichHitztarfutMutzar: '0001-01-01T00:00:00',
                        InsuredSalary: 10000.0,
                        PaymentCalculationMethodId: null,
                        LifeInsuranceAmount: 0.0,
                        LifeInsuranceUserCost: 0.0,
                        BasicLifeInsuranceAmount: 0.0,
                        DisabilityAmount: 7500.0,
                        DisabilityPercentage: 0.75,
                        DisabilityCost: 0.0,
                        DisabilityCostNonPercentage: 0.0,
                        BalanceForCapital: 0.0,
                        BalanceForPension: 0.0,
                        OneTimeDeposit: 0.0,
                        BrutoInterestRate: 0.0438,
                        CompensationAllocationPercentage: 0.0833,
                        CombinedCapitalPercentage: 0.0,
                        CombinedAllowancePercentage: 0.0,
                        EmployerAllocationPercentage: 0.065,
                        EmployeeAllocationPercentage: 0.06,
                        MonthlyDeposit: 2083.0,
                        ManagementFeeOfAccumulatedAmount: 0.0005,
                        IsManagementFeeOfAccumulatedAmountDecreasing: false,
                        ManagementFeeOfMonthlyAmount: 0.03,
                        ManagementFeeOfMonthlyAmountDecreasingType: 0,
                        IsManagementFeeOfMonthlyAmountDecreasing: false,
                        RetirementAge: 67,
                        FundsPercentageForRetirement: 0.0,
                        PensionAllowanceRelatives: 10000.0,
                        PensionAllowanceSpouse: 6000.0,
                        PensionAllowanceChildren: 4000.0,
                        PensionFactor: 197.7,
                        FutureValue: 0.0,
                        FutureCapitalValue: 0.0,
                        PredictedAllowance: 6557.852,
                        AssurancePayments: 240,
                        FundStatus: 0,
                        PolicyPresetId: 5,
                        MedicalSupplement: 0.0,
                        PensionEndInsuranceAge: 67
                    }
                ],
                client: {
                    MonthlyIncome: 0.0,
                    DateIssueID: null,
                    BaseSalary: 0.0,
                    AdditionalSalaryOption: 0,
                    OtherSalaryOption: 0,
                    AdditionalSalary: 0.0,
                    OtherSalary: 0.0,
                    HMO: '888',
                    Height: 180,
                    Weight: 80,
                    Shaban: null,
                    IsSmokingInLast2Years: 0,
                    IsSmokingInLast3Years: 0,
                    IsSmoke: 0,
                    SmokeStartDate: '2024-07-15T17:05:14+03:00',
                    SmokeFinishDate: null,
                    RelatedPersons: [
                        {
                            FamilyStatus: 0,
                            HMO: null,
                            BMI: 0.0,
                            OccupationId: 0,
                            Occupation: '',
                            ProfessionId: 0,
                            Profession: '',
                            BaseSalary: 0.0,
                            AdditionalSalary: 0.0,
                            OtherSalary: 0.0,
                            AdditionalSalaryOption: 0,
                            OtherSalaryOption: 0,
                            DangerousHobbiesId: 0,
                            DangerousHobbies: null,
                            PersonGuidId:
                                '184f668d-826f-4070-963a-0a37ab32ddeb',
                            AgentFirstName: '',
                            AgentLastName: null,
                            AgentPID: null,
                            ContactInfo: {
                                StreetName: 'הרצל 3,תל אביב - יפו',
                                HouseNumber: null,
                                POBox: null,
                                ZipCode: null,
                                City: null,
                                CityCode: 0,
                                HomePhoneNumber: null,
                                WorkPhoneNumber: null,
                                CellPhoneNumber: null,
                                EmailAddress: null,
                                EmailWorkAddress: null
                            },
                            IsSmoking: false,
                            PersonId: 0,
                            IsMale: true,
                            Birthdate: '1983-01-01T00:00:00+02:00',
                            FirstName: 'טסטרית',
                            LastName: 'אא טסטר',
                            FirstNameEnglish: '',
                            LastNameEnglish: '',
                            PID: '5959',
                            Passport: '',
                            RelationToClient: 1,
                            MonthlyIncome: 0.0,
                            RetirementAge: 67,
                            RoundedAge: 43.0,
                            DefaultPercentageOfInsurancePayment: 1.0,
                            OtherRelationType: null,
                            FatherName: '',
                            Employer: null,
                            Height: null,
                            Weight: null
                        },
                        {
                            FamilyStatus: 0,
                            HMO: null,
                            BMI: 0.0,
                            OccupationId: 0,
                            Occupation: '',
                            ProfessionId: 0,
                            Profession: '',
                            BaseSalary: 0.0,
                            AdditionalSalary: 0.0,
                            OtherSalary: 0.0,
                            AdditionalSalaryOption: 0,
                            OtherSalaryOption: 0,
                            DangerousHobbiesId: 0,
                            DangerousHobbies: null,
                            PersonGuidId:
                                'a122c86b-e28c-476e-832d-d1cb351a7117',
                            AgentFirstName: '',
                            AgentLastName: null,
                            AgentPID: null,
                            ContactInfo: {
                                StreetName: null,
                                HouseNumber: null,
                                POBox: null,
                                ZipCode: null,
                                City: null,
                                CityCode: 0,
                                HomePhoneNumber: null,
                                WorkPhoneNumber: null,
                                CellPhoneNumber: null,
                                EmailAddress: null,
                                EmailWorkAddress: null
                            },
                            IsSmoking: false,
                            PersonId: 0,
                            IsMale: true,
                            Birthdate: '2010-01-01T00:00:00+02:00',
                            FirstName: 'fgh',
                            LastName: 'אא טסטר',
                            FirstNameEnglish: '',
                            LastNameEnglish: '',
                            PID: '',
                            Passport: '',
                            RelationToClient: 2,
                            MonthlyIncome: 0.0,
                            RetirementAge: 67,
                            RoundedAge: 16.0,
                            DefaultPercentageOfInsurancePayment: 0.0,
                            OtherRelationType: null,
                            FatherName: '',
                            Employer: null,
                            Height: null,
                            Weight: null
                        }
                    ],
                    IsLegalBeneficiars: false,
                    AdditionalBeneficiaries: [],
                    DisabilityPercentageOfSalary: 0.75,
                    DefaultInterestRate: 0.035,
                    CapitalizationPercentageOfSalary: 0.5,
                    PensionPercentageOfSalary: 1.0,
                    CapitalizationAge: 90,
                    CapitalizationAgeSpouse: 90,
                    PensionPercentageOfSalarySpouse: 0.5,
                    CapitalizationAgeChild: 24,
                    PensionPercentageOfSalaryChild: 0.15,
                    PensionFactorForCapitalization: 0.7,
                    Article14: false,
                    USAResident: null,
                    USACitizen: null,
                    ForeignResident: false,
                    StatusEmployment: 2,
                    StartOfAgreement: '2024-07-15T17:05:14+03:00',
                    StartApplyingExtension: '2024-07-15T17:05:14+03:00',
                    IsExtensionOrder: false,
                    UnconditionedEligibility: 1,
                    RiskLevel: 0,
                    DateForCalc: '2025-09-03T00:00:00+03:00',
                    GuidId: '9765138f-dff5-483f-8d11-88b2568befd1',
                    SmokeYears: 0,
                    SmokeCigarettesPerDay: 0,
                    SmokeQuitYears: 0,
                    BMI: 24.6913580246914,
                    EmploymentStartDate: '2024-07-01T00:00:00+03:00',
                    ChangeDate: '2024-07-01T00:00:00+03:00',
                    ProfessionId: 0,
                    Profession: 'מהנדס',
                    OccupationId: 997722,
                    Occupation: 'מהנדס',
                    DangerousHobbies: 'אין תחביבים מסוכנים',
                    PreviousClaims: false,
                    DangerousHobbiesId: 0,
                    BankDetailsData: {
                        BankName: '',
                        BankNumber: '',
                        BranchName: '',
                        BrancNumber: '',
                        AccountNumber: '',
                        IsPolicyExist: false,
                        ExistingPolicyNumber: ''
                    },
                    FamilyStatus: 1,
                    PersonGuidId: '9765138f-dff5-483f-8d11-88b2568befd1',
                    AgentFirstName: 'בדיקות',
                    AgentLastName: 'בדיקות',
                    AgentPID: '1818',
                    ContactInfo: {
                        StreetName: 'הרצל',
                        HouseNumber: '3',
                        POBox: null,
                        ZipCode: '3094028',
                        City: 'תל אביב - יפו',
                        CityCode: 0,
                        HomePhoneNumber: '0526706924',
                        WorkPhoneNumber: null,
                        CellPhoneNumber: '0526706924',
                        EmailAddress: 'golan@twoteam.co.il',
                        EmailWorkAddress: null
                    },
                    IsSmoking: false,
                    PersonId: 0,
                    IsMale: false,
                    Birthdate: '1980-01-01T00:00:00+02:00',
                    FirstName: 'בדיקות',
                    LastName: 'אא טסטר',
                    FirstNameEnglish: '',
                    LastNameEnglish: '',
                    PID: '1818',
                    Passport: '',
                    RelationToClient: 0,
                    RetirementAge: 67,
                    RoundedAge: 46.0,
                    DefaultPercentageOfInsurancePayment: 0.0,
                    OtherRelationType: null,
                    FatherName: '',
                    Employer: {
                        Name: 'מעסיק',
                        CompanyNumber: '123456789',
                        CompanyContactInfo: {
                            StreetName: 'בן גוריון',
                            HouseNumber: '12',
                            POBox: null,
                            ZipCode: '556644',
                            City: 'חולון',
                            CityCode: 0,
                            HomePhoneNumber: null,
                            WorkPhoneNumber: '0528899663',
                            CellPhoneNumber: '0528899663',
                            EmailAddress: null,
                            EmailWorkAddress: null
                        },
                        ContactPersonName: 'משה',
                        ContactPersonContactInfo: {
                            StreetName: null,
                            HouseNumber: null,
                            POBox: null,
                            ZipCode: null,
                            City: null,
                            CityCode: 0,
                            HomePhoneNumber: null,
                            WorkPhoneNumber: '312',
                            CellPhoneNumber: '05345655889',
                            EmailAddress: 'asd@ads.co.il',
                            EmailWorkAddress: null
                        },
                        CollectiveNumber: null
                    }
                }
            };

            const result = await submitFormJob({
                payload: payload,
                userId: this.userId
            });

            if (result?.pending) {
                this.currentJobId = result?.job_id;

                const pollResult = await this.pollJob(result?.job_id);
                // TODO: need to check the result and change the notation
                console.log(
                    'pollResult: ',
                    JSON.stringify(pollResult, null, 2)
                );
                if (!pollResult || !pollResult.done) {
                    return;
                }
                const url = pollResult.result;
                console.log('url: ', url);

                if (!url || url === '') {
                    return;
                }

                console.log('mode: ', mode);
                if (mode === 'front') {
                    console.log('url: ', url);
                    const modal = this.template.querySelector('c-forms-modal');
                    modal.formUrl = url;
                    modal.open();
                } else if (mode === 'send') {
                    // TODO: add logic for sending url in relative channel(Whatsapp, Email, SMS etc.).
                    this.showToast(
                        'הטפסים נשלחו',
                        'קישור למילוי הטפסים נשלח בהצלחה.',
                        'success'
                    );
                }
            }
        } catch (err) {
            console.error(JSON.parse(JSON.stringify(err)));
            this.showToast(
                labelError,
                err.body?.message || err.message,
                'error'
            );
        } finally {
            this.isLoading = false;
        }
    }

    async pollJob(jobId) {
        let tries = 0,
            MAX_TRIES = 40;
        const delay = (ms) =>
            new Promise((resolve) => window.setTimeout(resolve, ms));
        let lastPollResult = null;

        /* eslint-disable no-await-in-loop */
        while (tries < MAX_TRIES) {
            let pollResult = await pollFormsJob({ jobId });
            lastPollResult = pollResult;
            console.log(
                'lastPollResult: ',
                JSON.stringify(lastPollResult, null, 2)
            );
            if (lastPollResult.done) {
                break;
            }
            if (lastPollResult.isError || lastPollResult?.status === 'error') {
                lastPollResult = false;
                break;
            }
            /* eslint-disable-next-line @lwc/lwc/no-async-operation */
            await delay(1500);
            tries++;
        }
        if (!lastPollResult) {
            this.showToast(
                labelError,
                'תקלה פנימית במחשבון - שאיבת סטטוס',
                'error'
            );
            return null;
        }
        if (lastPollResult?.errors) {
            this.showToast(
                labelError,
                lastPollResult?.message || 'שגיאה מהשרת',
                'error'
            );
            return null;
        }
        return lastPollResult;
    }

    handleModalClose() {
        this.formUrl = null;
    }

    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
    }
}