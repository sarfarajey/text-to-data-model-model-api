/**
 * Text → Data Model (LWC Controller)
 * ----------------------------------
 * Purpose:
 *   Send user text to Apex for resolution (Models API under the hood) and
 *   bind STRICT JSON results (objects, fields, relations, overallNotes) to the UI.
 *
 * Responsibilities:
 *   - Two-way bind textarea input
 *   - Call Apex: resolveToModelJson({ inputText })
 *   - Parse STRICT JSON; minimal repair for accidental ```json fences
 *   - Bind objects[] and overallNotes for preview
 *
 * Error Handling:
 *   - Keep UI errors terse; log details to console for dev triage.
 *   - Consider adding toasts/spinners for production UX.
 *
 * Security:
 *   - Never eval or execute returned content. Treat it as data, not code.
 */
import { LightningElement, track } from 'lwc';
import resolveToModelJson from '@salesforce/apex/DataModelResolverService.resolveToModelJson';

export default class TextToModel extends LightningElement {
  @track inputText = '';
  @track loading = false;
  @track objects = [];
  @track overallNotes = '';

  fieldCols = [
    { label: 'Field', fieldName: 'fieldApiName' },
    { label: 'Why', fieldName: 'rationale' }
  ];
  relationCols = [
    { label: 'Path (up to 5 levels)', fieldName: 'relationPath' },
    { label: 'Why', fieldName: 'rationale' }
  ];

  onInput(e) { this.inputText = e.target.value; }

  async analyze() {
    this.loading = true;
    this.objects = []; this.overallNotes = '';
    try {
      const raw = await resolveToModelJson({ inputText: this.inputText });
      let parsed;
      try { parsed = JSON.parse(raw); }
      catch (e) {
        // minimal repair: strip code fences, retry parse
        parsed = JSON.parse(raw.replace(/```json|```/g, ''));
      }
      this.objects = parsed.objects || [];
      this.overallNotes = parsed.overallNotes || '';
    } catch (e) {
      this.overallNotes = 'Error analyzing text.';
    } finally {
      this.loading = false;
    }
  }
}
