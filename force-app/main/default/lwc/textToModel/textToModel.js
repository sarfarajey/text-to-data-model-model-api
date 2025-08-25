/**
 * Text → Data Model & Data (LWC Controller)
 * ------------------------------------------
 * Purpose:
 * Send user text to Apex for resolution (Models API under the hood) and
 * bind STRICT JSON results (objects, fields with values, relations, overallNotes) to the UI.
 *
 * Responsibilities:
 * - Two-way bind textarea input.
 * - Call Apex: resolveToModelJson({ inputText }).
 * - Parse STRICT JSON; includes minimal repair for accidental ```json fences.
 * - Bind objects[] (with field values) and overallNotes for preview in data tables.
 *
 * Error Handling:
 * - Keep UI errors terse; log details to the console for developer triage.
 * - Consider adding toasts/spinners for a production-grade user experience.
 *
 * Security:
 * - Never eval() or execute returned content. Treat it as data, not code.
 * - Data values are rendered as text and are not executed.
 */
import { LightningElement, track } from 'lwc';
import resolveToModelJson from '@salesforce/apex/DataModelResolverService.resolveToModelJson';

export default class TextToModel extends LightningElement {
  @track inputText = '';
  @track loading = false;
  @track objects = [];
  @track overallNotes = '';

  // Column definitions for the lightning-datatable displaying fields.
  // A 'Value' column has been added to show the data extracted by the model.
  fieldCols = [
    { label: 'Field', fieldName: 'fieldApiName', type: 'text' },
    { label: 'Value', fieldName: 'value', type: 'text' }, // ADDED: Displays the extracted data.
    { label: 'Why', fieldName: 'rationale', type: 'text' }
  ];

  // Column definitions for the lightning-datatable displaying relationships.
  relationCols = [
    { label: 'Path (up to 5 levels)', fieldName: 'relationPath', type: 'text' },
    { label: 'Why', fieldName: 'rationale', type: 'text' }
  ];

  /**
   * Handles changes to the input textarea and updates the component's state.
   * @param {Event} e - The onchange event.
   */
  onInput(e) {
    this.inputText = e.target.value;
  }

  /**
   * Initiates the analysis process by calling the Apex controller.
   */
  async analyze() {
    if (!this.inputText) {
      this.overallNotes = 'Please enter some text to analyze.';
      return;
    }
    this.loading = true;
    this.objects = [];
    this.overallNotes = '';

    try {
      // Call the Apex method to get the model's analysis.
      const rawJson = await resolveToModelJson({ inputText: this.inputText });
      let parsed;

      try {
        // Attempt to parse the JSON response.
        parsed = JSON.parse(rawJson);
      } catch (e) {
        // If parsing fails, attempt a minimal repair by stripping common markdown fences
        // that models sometimes include, then retry parsing.
        console.warn('Initial JSON parsing failed, attempting to repair...', rawJson);
        const repairedJson = rawJson.replace(/```json|```/g, '').trim();
        parsed = JSON.parse(repairedJson);
      }

      // Bind the parsed data to the component's tracked properties, triggering a UI update.
      this.objects = parsed.objects || [];
      this.overallNotes = parsed.overallNotes || '';

    } catch (error) {
      console.error('Error analyzing text:', error);
      this.overallNotes = 'An error occurred while analyzing the text. Please check the console for details.';
    } finally {
      this.loading = false;
    }
  }
}
