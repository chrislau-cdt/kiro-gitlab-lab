# Application Conventions

## Language & Runtime
- TypeScript with strict mode enabled
- Bun as the runtime and package manager
- Hono.js as the web framework

## Code Style
- Use double quotes for strings
- Use semicolons
- Use async/await over raw promises
- Use explicit return types on exported functions

## Project Structure
- `src/routes/` — Route handlers, one file per resource
- `src/db/` — Database client and data access functions
- `src/middleware/` — Hono middleware (error handling, validation)
- `src/types.ts` — Shared TypeScript interfaces
- `tests/` — Test files mirroring src structure

## API Design
- RESTful endpoints returning JSON
- Consistent error response format: `{ "error": "message" }`
- HTTP status codes: 200 OK, 201 Created, 400 Bad Request, 404 Not Found, 500 Internal Error
- Input validation on all write endpoints

## Testing
- Use `bun:test` for unit tests
- Mock external dependencies (DynamoDB) in tests
- Test both success and error paths

## Security
- Never hardcode credentials — use environment variables
- Validate and sanitize all user input
- Use parameterized queries for DynamoDB operations
