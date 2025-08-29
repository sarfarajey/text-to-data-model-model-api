# Text → Salesforce Data Model with Models API

Turn free text into Salesforce-aware objects and relationships using the **Models API Apex classes** and a simple **Lightning Web Component**.

## What this project does
- Converts unstructured text into structured Salesforce data models.
- Uses your org’s schema (via `SfMetaCatalogService`) so the model knows real objects/fields.
- Supports multiple objects and relationships up to 5 levels deep.
- Returns **strict JSON** describing objects, fields, and relation paths.
- Preview results in the `textToModel` LWC before taking action.

## Components
- **Apex**
  - `SfMetaCatalogService` – builds a compact org schema snapshot (objects, fields, lookups, children).
  - `DataModelResolverService` – calls `aiplatform.ModelsAPI.createChatGenerations` with schema + user text, returns JSON.
- **LWC**
  - `textToModel` (HTML, JS, XML) – front-end to input text, invoke Apex, and render results.

## Prerequisites
- Salesforce org with API v60.0+ (tested with v64.0).
- Models API enabled and a model alias configured (e.g., `sfdc_ai__DefaultOpenAIGPT4OmniMini`).
- Permissions to deploy Apex classes and Lightning Web Components.

## Installation
1. Clone this repo:
   ```bash
   git clone https://github.com/your-org/text-to-data-model.git
   cd text-to-data-model
   ```
2. Deploy code to your Salesforce org (using `sf project deploy start` or Metadata API).
3. Verify the following components exist in your org:
   - `SfMetaCatalogService`
   - `DataModelResolverService`
   - `textToModel` LWC

## Usage
1. Add the **Text → Salesforce Data Model** component (`textToModel`) to an App Page, Home Page, or Record Page via Lightning App Builder.
2. Paste free text into the input box and click **Analyze**.
3. The model returns JSON with:
   - Objects (with confidence and rationale)
   - Fields chosen
   - Relationship paths (up to 5 levels)
   - Overall notes
4. Review the preview tables. Extend this sample to insert records or trigger automation.

## Example Prompts
### Explicit object mapping
- “Create an *Opportunity* named ‘ACME Q3 Expansion’ for *Account* ACME Corp with a *Quote* and *QuoteLineItem* records for products.”

### Implicit object mapping
- “Customer says their scanner failed after 200 pages, they want a fix under their SLA.”  
  → Maps to *Case, Asset, Entitlement, Contact, Account*.

More examples are included in the blog post linked below.

## Why this matters
- Model knows your entire schema, not just a static list.
- Handles multiple objects in one pass.
- Eliminates brittle text parsing and manual mapping.
- Usable intake layer for Sales, Service, or custom apps.

## Testing
Unit tests should not make real callouts. Instead, inject a fake `ModelsAPI` client into `DataModelResolverService` that returns canned responses.

Example strategy:
- Create a fake implementation of the `createChatGenerations` method.
- Return a minimal JSON string (e.g., one Case with Subject field).
- Assert the service returns a valid envelope and that parsing works.
- Test edge cases: empty generations, malformed JSON (with ```json fences).

This makes the test suite fast and deterministic while still validating parsing and logic.

## Resources
- Blog post: [From Free Text to Salesforce Data Model with Models API](https://medium.com/@sarfarajey/snippet-from-free-text-to-your-salesforce-data-model-c922f6f43730)
- Salesforce Docs: [Access Models API with Apex](https://developer.salesforce.com/docs/einstein/genai/guide/access-models-api-with-apex.html)

## License
MIT
