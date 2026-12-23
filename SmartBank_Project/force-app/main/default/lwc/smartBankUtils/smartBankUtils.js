import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export function reduceError(e) {
    if (e && e.body) {
        if (Array.isArray(e.body)) {
            return e.body.map((b) => b.message).join(', ');
        }
        if (e.body.message) {
            return e.body.message;
        }
    }
    return (e && e.message) || 'Unexpected error';
}

export function newKey() {
    if (typeof crypto !== 'undefined' && crypto.randomUUID) {
        return crypto.randomUUID();
    }
    return 'k' + Date.now() + Math.random().toString(36).slice(2, 12);
}

export function downloadBase64(fileName, mimeType, base64) {
    const bytes = atob(base64);
    const arr = new Uint8Array(bytes.length);
    for (let i = 0; i < bytes.length; i++) {
        arr[i] = bytes.charCodeAt(i);
    }
    const url = URL.createObjectURL(new Blob([arr], { type: mimeType }));
    const a = document.createElement('a');
    a.href = url;
    a.download = fileName;
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
}

export function accountOptions(accounts) {
    return (accounts || [])
        .filter((a) => a.status === 'Active')
        .map((a) => ({ label: a.accountType + ' ' + a.maskedNumber, value: a.id }));
}

export function notify(component, title, message, variant) {
    component.dispatchEvent(
        new ShowToastEvent({ title, message: String(message), variant: variant || 'info', mode: 'dismissible' })
    );
}
