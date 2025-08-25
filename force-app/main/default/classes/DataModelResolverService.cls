/**
 * Text → Salesforce Data Model & Data (Org‑Aware) via Models API
 * ----------------------------------------------------------------
 * Purpose:
 * Resolve free text into Salesforce objects, fields, data values, and relationship paths
 * using the official Models API Apex classes (chat generations).
 *
 * How it works:
 * 1) Builds a system message that embeds a compact org catalog (from Schema.describe),
 * so the model “knows” your real objects/fields without hard‑coded lists.
 * 2) Instructs the model to extract data values for each field (e.g., 'ACME Corp' for Name).
 * 3) Sends the user text as the user message and calls
 * aiplatform.ModelsAPI.createChatGenerations(...).
 * 4) Expects STRICT JSON (no prose) describing:
 * - objects[]: { objectApiName, fields[{fieldApiName, value, rationale}], relations[], confidence, rationale }
 * - overallNotes: string
 * 5) Returns the raw JSON string to the LWC for parsing and preview.
 *
 * Scope:
 * - Supports multiple objects per request.
 * - Supports relation paths up to 5 levels (parents/children/siblings).
 * - Extracts data values for fields.
 *
 * Security & Safety:
 * - Do not trust model output blindly. Downstream code must validate
 * object/field names and sanitize data values before any DML.
 * - Avoid echoing raw model text into logs where it could include PII.
 */
public with sharing class DataModelResolverService {
    // Inner classes define the structured response expected from the model.
    public class ResolutionRequest { public String inputText; }

    public class FieldSel {
        public String fieldApiName;
        public Object value; // Captures the extracted data value from the text.
        public String rationale;
    }

    public class RelationSel {
        public String relationPath; // e.g., Account -> Parent -> Owner
        public String rationale;
    }

    public class ObjectSel {
        public String objectApiName;
        public List<FieldSel> fields;
        public List<RelationSel> relations; // chains up to 5 levels
        public String confidence;           // high/medium/low
        public String rationale;
    }

    public class ResolutionResponse {
        public List<ObjectSel> objects; // multiple allowed
        public String overallNotes;
    }

    @AuraEnabled(cacheable=false)
    public static String resolveToModelJson(String inputText) {
        // 1) Build a fresh, compact catalog of the org's schema.
        SfMetaCatalogService.Catalog cat = SfMetaCatalogService.buildCatalog();

        // 2) Construct the system prompt.
        // This prompt instructs the AI on its role, the required output format (strict JSON),
        // and includes the org schema catalog to make it org-aware.
        // It now explicitly asks the model to extract the 'value' for each field.
        String systemPrompt =
'You are a Salesforce data-model resolver. Map the user intent to Salesforce objects, fields, and relationships.\n' +
'- For each field identified, extract its corresponding VALUE from the user text (e.g., for field "Amount", extract "125000").\n' +
'- Use only objects/fields that exist in THIS ORG (catalog below).\n' +
'- Return multiple relevant objects if applicable. Consider parents, children, and lateral (sibling) objects.\n' +
'- Relationship chains may be up to 5 levels.\n' +
'- Output STRICT JSON that matches this schema, including the "value" for each field:\n' +
'{ "objects":[ { "objectApiName": "Account", "fields":[{"fieldApiName":"Name", "value":"ACME Corp", "rationale":"..." }], "relations":[{"relationPath":"Account->Parent->Owner","rationale":"..."}], "confidence":"high", "rationale":"..." } ], "overallNotes":"..." }\n' +
'Do not include markdown. Do not include explanations outside JSON.\n' +
'CATALOG:\n' + JSON.serialize(cat);

        // 3) Build the chat request for the Models API.
        aiplatform.ModelsAPI.createChatGenerations_Request req = new aiplatform.ModelsAPI.createChatGenerations_Request();
        req.modelName = 'sfdc_ai__DefaultOpenAIGPT4OmniMini'; // Example configured model alias
        aiplatform.ModelsAPI_ChatGenerationsRequest body = new aiplatform.ModelsAPI_ChatGenerationsRequest();

        List<aiplatform.ModelsAPI_ChatMessageRequest> msgs = new List<aiplatform.ModelsAPI_ChatMessageRequest>();

        // System message sets the context and rules for the AI model.
        aiplatform.ModelsAPI_ChatMessageRequest sys = new aiplatform.ModelsAPI_ChatMessageRequest();
        sys.role = 'system';
        sys.content = systemPrompt;
        msgs.add(sys);

        // User message contains the actual text to be analyzed.
        aiplatform.ModelsAPI_ChatMessageRequest user = new aiplatform.ModelsAPI_ChatMessageRequest();
        user.role = 'user';
        user.content = inputText;
        msgs.add(user);

        body.messages = msgs;
        req.body = body;

        // 4) Call the Models API and handle the response.
        String jsonOut;
        try {
            aiplatform.ModelsAPI api = new aiplatform.ModelsAPI();
            aiplatform.ModelsAPI.createChatGenerations_Response resp = api.createChatGenerations(req);

            // Extract the generated content from the response.
            if (resp != null && resp.Code200 != null && resp.Code200.generationDetails != null &&
                resp.Code200.generationDetails.generations != null && !resp.Code200.generationDetails.generations.isEmpty()) {
                jsonOut = resp.Code200.generationDetails.generations[0].content;
            } else {
                // Provide a default empty response if the model returns nothing.
                jsonOut = '{"objects":[],"overallNotes":"No content generated"}';
            }
        } catch (aiplatform.ModelsAPI.createChatGenerations_ResponseException e) {
            // Return a structured error envelope if the API call fails.
            jsonOut = '{"objects":[],"overallNotes":"Models API error: ' + String.valueOf(e.responseCode) + '"}';
        }
        return jsonOut;
    }
}
