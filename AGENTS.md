# Regles del projecte

- No facis servir mai RTTI. Accedeix a les propietats directament mitjançant tipus coneguts en temps de compilació.

### Delphi VCL and FMX Demos and Tests

- Always use native `.dfm` (VCL) or `.fmx` (FMX) form files.
- Declare all static controls, components, properties, layouts and event handler assignments in these files.
- Do not create or configure static controls programmatically in Pascal.
- Keep `.pas` units as small, clean and readable as possible, containing only functional logic.
- Create controls dynamically only when strictly necessary.
- Ensure all forms can be opened and edited using the Delphi IDE visual designer.
- Follow standard Delphi project structure and conventions.
- Apply these rules when creating or modifying existing demos and tests.
### Charts

- Always use TeeChart for charts on all platforms. Keep the existing HTML drill comparison only as an explicit opt-in, with TeeChart as the default.
