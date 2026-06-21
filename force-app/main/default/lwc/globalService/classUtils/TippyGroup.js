//@ts-check

export class TippyGroup {
    group = [];

    addToGroup(tippyInstance) {
        this.group.push(tippyInstance);
    }

    removeFromGroup(tippyInstance) {
        const index = this.group.findIndex(
            (item) => item.id === tippyInstance.id
        );
        if (index < 0) {
            return;
        }
        this.group.splice(index, 1);
    }

    hideAll() {
        this.group.forEach((item) => {
            if (item.state.isVisible) {
                item.hide();
            }
        });
    }
}