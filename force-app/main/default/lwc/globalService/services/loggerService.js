class LoggerService {
    showLogs = true;
    enableLogs() {
        this.showLogs = true;
    }

    disableLogs() {
        this.showLogs = false;
    }

    log(...args) {
        if (this.showLogs) {
            console.log(...args);
        }
    }
    info(...args) {
        if (this.showLogs) {
            console.info(...args);
        }
    }
    warn(...args) {
        if (this.showLogs) {
            console.warn(...args);
        }
    }
    error(...args) {
        if (this.showLogs) {
            console.error(...args);
        }
    }

    logGreen(logName, ...args) {
        const styles = this.buildLogTitleStyles('green');
        this.colorLog(logName, styles, ...args);
    }
    logBlue(logName, ...args) {
        const styles = this.buildLogTitleStyles('blue');
        this.colorLog(logName, styles, ...args);
    }

    colorLog(logName, styles, ...args) {
        this.log(`%c ${logName} `, styles, ...args);
    }

    buildLogTitleStyles(bgColor = 'blue', color = 'white') {
        return `background: ${bgColor}; color: ${color};font-weight:bold;border-radius:4px`;
    }
}

export const loggerService = new LoggerService();