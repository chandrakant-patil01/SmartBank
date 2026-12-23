import { LightningElement } from 'lwc';
import getMyKycDocuments from '@salesforce/apex/KYCController.getMyKycDocuments';
import submitKycWithFile from '@salesforce/apex/KYCController.submitKycWithFile';
import { reduceError, notify, validateForm } from 'c/smartBankUtils';

const MAX_BYTES = 2 * 1024 * 1024;

export default class SmartBankKyc extends LightningElement {
    docs = [];
    documentType = 'Identity Proof';
    maskedReference = '';
    fileName;
    fileData;
    isBusy = false;

    typeOptions = [
        { label: 'Identity Proof', value: 'Identity Proof' },
        { label: 'Address Proof', value: 'Address Proof' },
        { label: 'Photograph', value: 'Photograph' },
        { label: 'Income Proof', value: 'Income Proof' },
        { label: 'Other', value: 'Other' }
    ];

    connectedCallback() {
        this.load();
    }

    get rows() {
        return this.docs.map((d) => ({
            ...d,
            chip: 'sb-chip ' + (d.status === 'Verified' ? 'sb-chip-green' : d.status === 'Pending' ? 'sb-chip-amber' : 'sb-chip-rose'),
            hasNotes: !!d.reviewNotes
        }));
    }
    get hasDocs() { return this.docs.length > 0; }
    get fileLabel() { return this.fileName ? 'Selected: ' + this.fileName : 'No file selected'; }

    async load() {
        try {
            this.docs = await getMyKycDocuments();
        } catch (e) {
            notify(this, 'Could not load KYC documents', reduceError(e), 'error');
        }
    }

    handleType(e) { this.documentType = e.detail.value; }
    handleRef(e) { this.maskedReference = e.detail.value; }

    handleFile(e) {
        const file = e.target.files && e.target.files[0];
        this.fileName = undefined;
        this.fileData = undefined;
        if (!file) {
            return;
        }
        if (file.size > MAX_BYTES) {
            notify(this, 'File too large', 'Choose a file smaller than 2 MB.', 'error');
            e.target.value = null;
            return;
        }
        const reader = new FileReader();
        reader.onload = () => {
            const result = String(reader.result);
            this.fileData = result.substring(result.indexOf(',') + 1);
            this.fileName = file.name;
        };
        reader.onerror = () => notify(this, 'Could not read the file', 'Try another file.', 'error');
        reader.readAsDataURL(file);
    }

    async handleSubmit() {
        if (!validateForm(this.template)) {
            return;
        }
        if (!this.fileData) {
            notify(this, 'Choose a document', 'Select a PDF, JPG or PNG file to upload.', 'error');
            return;
        }
        this.isBusy = true;
        try {
            await submitKycWithFile({
                documentType: this.documentType,
                maskedReference: this.maskedReference,
                fileName: this.fileName,
                base64Data: this.fileData
            });
            notify(this, 'KYC submitted', 'A bank employee will verify your document.', 'success');
            this.documentType = 'Identity Proof';
            this.maskedReference = '';
            this.fileName = undefined;
            this.fileData = undefined;
            const input = this.template.querySelector('input[type="file"]');
            if (input) {
                input.value = null;
            }
            await this.load();
        } catch (e) {
            notify(this, 'KYC not submitted', reduceError(e), 'error');
        } finally {
            this.isBusy = false;
        }
    }
}
