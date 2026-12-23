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
    const isText = !!mimeType && mimeType.indexOf('text/') === 0;
    const a = document.createElement('a');
    let url;
    if (isText) {
        // Lightning Web Security rejects Blobs with a text/csv type, so text files use a data URI (no Blob).
        // The UTF-8 byte order mark makes Excel show the rupee sign and accents correctly.
        a.href = 'data:text/csv;charset=utf-8;base64,' + btoa('\u00ef\u00bb\u00bf' + bytes);
    } else {
        const arr = new Uint8Array(bytes.length);
        for (let i = 0; i < bytes.length; i++) {
            arr[i] = bytes.charCodeAt(i);
        }
        url = URL.createObjectURL(new Blob([arr], { type: mimeType }));
        a.href = url;
    }
    a.download = fileName;
    a.style.display = 'none';
    document.body.appendChild(a);
    a.click();
    // Remove/revoke later: doing it straight after the click can cancel the download in some browsers.
    setTimeout(() => {
        if (a.parentNode) {
            a.parentNode.removeChild(a);
        }
        if (url) {
            URL.revokeObjectURL(url);
        }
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
