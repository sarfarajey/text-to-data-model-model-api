/**
 * Text → Salesforce Data Model (Org‑Aware) via Models API
 * ------------------------------------------------------
 * Purpose:
 *   Resolve free text into Salesforce objects, fields, and relationship paths
 *   using the official Models API Apex classes (chat generations).
 *
 * How it works:
 *   1) Builds a system message that embeds a compact org catalog (from Schema.describe),
 *      so the model “knows” your real objects/fields without hard‑coded lists.
 *   2) Sends the user text as the user message and calls
 *      aiplatform.ModelsAPI.createChatGenerations(...).
 *   3) Expects STRICT JSON (no prose) describing:
 *        - objects[]: { objectApiName, fields[], relations[], confidence, rationale }
 *        - overallNotes: string
 *   4) Returns the raw JSON string to the LWC for parsing and preview.
 *
 * Scope:
 *   - Supports multiple objects per request.
 *   - Supports relation paths up to 5 levels (parents/children/siblings).
 *
 * Security & Safety:
 *   - Do not trust model output blindly. Downstream code must validate
 *     object/field names against Schema APIs before any DML.
 *   - Avoid echoing raw model text into logs where it could include PII.
 *
 * Configuration:
 *   - Model alias: set req.modelName to your org‑configured model (e.g., sfdc_ai__DefaultOpenAIGPT4OmniMini).
 *   - Keep the org catalog compact to control tokens.
 *
 * Testing:
 *   - Prefer dependency injection (DI) for the Models API client so tests can
 *     inject a fake that returns canned responses (no callouts).
 *   - Include tests for: valid JSON, fenced JSON (```json ... ```), empty generations.
 *
 * Operational Notes:
 *   - If the model returns nothing, the method should still return a valid JSON envelope:
 *       {"objects":[],"overallNotes":"No content generated"}
 *   - This keeps the LWC resilient and avoids null checks everywhere.
  */

public with sharing class DataModelResolverService {
    public class ResolutionRequest { public String inputText; }
    public class FieldSel { public String fieldApiName; public String rationale; }
    public class RelationSel { public String relationPath; public String rationale; } // e.g., Account -> Parent -> Owner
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
        // 1) Build fresh org catalog
        SfMetaCatalogService.Catalog cat = SfMetaCatalogService.buildCatalog();

        // 2) System prompt with JSON schema instruction
        String systemPrompt =
'You are a Salesforce data-model resolver. Map the user intent to Salesforce objects, fields, and relationships.\n' +
'- Use only objects/fields that exist in THIS ORG (catalog below).\n' +
'- Return multiple relevant objects if applicable. Consider parents, children, and lateral (sibling) objects.\n' +
'- Relationship chains may be up to 5 levels.\n' +
'- Output STRICT JSON that matches this schema:\n' +
'{ "objects":[ { "objectApiName": "Account", "fields":[{"fieldApiName":"Name","rationale":"..." }], "relations":[{"relationPath":"Account->Parent->Owner","rationale":"..."}], "confidence":"high|medium|low", "rationale":"..." } ], "overallNotes":"..." }\n' +
'Do not include markdown. Do not include explanations outside JSON.\n' +
'CATALOG:\n' + JSON.serialize(cat);

        // 3) Build chat request
        aiplatform.ModelsAPI.createChatGenerations_Request req = new aiplatform.ModelsAPI.createChatGenerations_Request();
        req.modelName = 'sfdc_ai__DefaultOpenAIGPT4OmniMini'; // example configured model
        aiplatform.ModelsAPI_ChatGenerationsRequest body = new aiplatform.ModelsAPI_ChatGenerationsRequest();

        List<aiplatform.ModelsAPI_ChatMessageRequest> msgs = new List<aiplatform.ModelsAPI_ChatMessageRequest>();

        aiplatform.ModelsAPI_ChatMessageRequest sys = new aiplatform.ModelsAPI_ChatMessageRequest();
        sys.role = 'system';
        sys.content = systemPrompt;
        msgs.add(sys);

        aiplatform.ModelsAPI_ChatMessageRequest user = new aiplatform.ModelsAPI_ChatMessageRequest();
        user.role = 'user';
        user.content = inputText;
        msgs.add(user);

        body.messages = msgs;
        req.body = body;

        // 4) Call Models API (chat generations)
        String jsonOut;
        try {
            aiplatform.ModelsAPI api = new aiplatform.ModelsAPI();
            aiplatform.ModelsAPI.createChatGenerations_Response resp = api.createChatGenerations(req);
            if (resp != null && resp.Code200 != null && resp.Code200.generationDetails != null &&
                resp.Code200.generationDetails.generations != null && !resp.Code200.generationDetails.generations.isEmpty()) {
                jsonOut = resp.Code200.generationDetails.generations[0].content;
            } else {
                jsonOut = '{"objects":[],"overallNotes":"No content generated"}';
            }
        } catch (aiplatform.ModelsAPI.createChatGenerations_ResponseException e) {
            // Return a structured error envelope
            jsonOut = '{"objects":[],"overallNotes":"Models API error: ' + String.valueOf(e.responseCode) + '"}';
        }
        return jsonOut;
    }
}
