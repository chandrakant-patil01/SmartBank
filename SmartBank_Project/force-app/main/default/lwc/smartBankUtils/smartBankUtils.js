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
    const isText = mimeType && mimeType.indexOf('text/') === 0;
    // UTF-8 byte order mark so Excel opens text files (CSV) with the rupee sign and accents intact.
    const parts = isText ? [new Uint8Array([0xef, 0xbb, 0xbf]), arr] : [arr];
    const url = URL.createObjectURL(new Blob(parts, { type: isText ? mimeType + ';charset=utf-8' : mimeType }));
    const a = document.createElement('a');
    a.href = isText ? 'data:' + mimeType + ';charset=utf-8;base64,' + btoa(unescape(encodeURIComponent('\ufeff')) + bytes) : url;
    a.download = fileName;
    a.style.display = 'none';
    document.body.appendChild(a);
    a.click();
    // Revoke later: revoking straight after click can cancel the download in some browsers.
    setTimeout(() => {
        if (a.parentNode) {
            a.parentNode.removeChild(a);
        }
        URL.revokeObjectURL(url);
    }, 1500);
}

export function accountOptions(accounts) {
    return (accounts || [])
        .filter((a) => a.status === 'Active')
        .map((a) => ({ label: a.accountType + ' ' + a.maskedNumber, value: a.id }));
}

/**
 * Toast helper. The customer portal hosts its own toast stack (it listens for "sbtoast" and cancels the event);
 * anywhere else (staff workspace) the standard Lightning toast is used.
 */
export function notify(component, title, message, variant) {
    const text = String(message);
    const v = variant || 'info';
    const handled = !component.dispatchEvent(
        new CustomEvent('sbtoast', { detail: { title, message: text, variant: v }, bubbles: true, composed: true, cancelable: true })
    );
    if (!handled) {
        component.dispatchEvent(new ShowToastEvent({ title, message: text, variant: v, mode: 'dismissible' }));
    }
}

/** Shows the browser/Lightning validity message on every field of a form and returns true only if all are valid. */
export function validateForm(root, selector) {
    const fields = [...root.querySelectorAll(selector || 'lightning-input, lightning-combobox, lightning-textarea, lightning-radio-group')];
    let ok = true;
    fields.forEach((el) => {
        if (typeof el.reportValidity === 'function') {
            if (!el.reportValidity()) {
                ok = false;
            }
        } else if (typeof el.checkValidity === 'function' && !el.checkValidity()) {
            ok = false;
        }
    });
    return ok;
}
