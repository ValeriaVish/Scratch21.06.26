//@ts-check
class FormsService {
    /**
     *
     * @param {*} eventTarget
     */
    fieldChangedHandler(eventTarget) {
        const { name, value, type, checked } = eventTarget;
        const fieldValue = type === ('checkbox' || 'toggle') ? checked : value;
        return { [name]: fieldValue };
    }
}

export const formsService = new FormsService();