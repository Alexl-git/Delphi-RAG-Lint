{ Schema8Pins.inc -- 1.63 lane RG-MODEL: how a pinned schema-7 expectation reads once schema 8 (contract C3) is current.
  Included by the older schema tests so their v7 plan / backup literals stay readable as written in 1.61.
  1.67 (TT-1): schema 9 appends DL_DATASET_HOMES last; Pin9 / V9_TRAILERS read a v7 literal as the schema-9 build prints it. }

const
  { The columns schema 8 appends to DL_FIELDS_INFO, then the three FIB$-table adds (N1, E2a), as the migration plan lists them. }
  V8_PLAN_ADDS = ', FIELD_POSITION, DEFAULT_SOURCE, COMPUTED_SOURCE, IDENTITY_TYPE, IDENTITY_START, IDENTITY_INCREMENT, ' +
    'FIELD_PRECISION, CHARSET, COLLATION, DB_DESCRIPTION, FIB_VERSION, add DL_DATASETS_INFO.FIB_VERSION, add DL_ENUMVALUES.ORDINAL, ' +
    'LEGACY_CODE, CAPTION, IS_FILLER, add DL_ERROR_MESSAGES.FIB_VERSION';
  { The schema-8 adds of the schema-fact tables; only a file of schema 2 or later has those tables to alter. }
  V8_PLAN_FACTS = ', add DL_DOMAINS.COLLATION, DB_DESCRIPTION, add DL_CONSTRAINTS.CHECK_SOURCE, INDEX_NAME, INDEX_DESCENDING, ' +
    'add DL_GENERATORS.INITIAL_VALUE, INCREMENT_BY, DB_DESCRIPTION';
  V8_PLAN_CREATES = ', DL_TABLES_INFO, DL_INDICES, DL_INDEX_SEGMENTS, DL_ENUM_TYPES';
  { The empty trailers a schema-8 text backup adds after #end DL_GRID_CONTAINERS. }
  V8_TRAILERS = '#end DL_TABLES_INFO 0' + #13#10 + '#end DL_INDICES 0' + #13#10 + '#end DL_INDEX_SEGMENTS 0' + #13#10 +
    '#end DL_ENUM_TYPES 0' + #13#10;
  { The empty trailers a schema-9 text backup adds: the schema-8 ones, then DL_DATASET_HOMES (1.67, TT-1). }
  V9_TRAILERS = V8_TRAILERS + '#end DL_DATASET_HOMES 0' + #13#10;

{ A 1.61 "vN -> v7" migration plan as the schema-8 build prints it. }
function Pin8(const pPlan7: string): string;
var
  vAdds: string;
begin
  Result := pPlan7.Replace(' -> v7: ', ' -> v8: ').Replace('user_version 7', 'user_version 8').Replace(
    'DL_GRID_CONTAINERS, ', 'DL_GRID_CONTAINERS' + V8_PLAN_CREATES + ', ');
  vAdds := V8_PLAN_ADDS + (if Result.Contains('DL_DOMAINS') then '' else V8_PLAN_FACTS);
  Result := Result.Replace('FIELD_PROPS, ', 'FIELD_PROPS' + vAdds + ', ');
end;

{ The same plan as the schema-9 build prints it: schema 9 creates DL_DATASET_HOMES right after DL_ENUM_TYPES (1.67, TT-1). }
function Pin9(const pPlan7: string): string;
begin
  Result := Pin8(pPlan7).Replace(' -> v8: ', ' -> v9: ').Replace('user_version 8', 'user_version 9').Replace('DL_ENUM_TYPES, ', 'DL_ENUM_TYPES, DL_DATASET_HOMES, ');
end;

{ The empty trailers a schema-10 text backup adds: the schema-9 ones, then DL_FIELD_PROVENANCE (1.69, TT-RECON-ENG). }
const
  V10_TRAILERS = V9_TRAILERS + '#end DL_FIELD_PROVENANCE 0' + #13#10;

{ The same plan as the schema-10 build prints it: schema 10 creates DL_FIELD_PROVENANCE right after DL_DATASET_HOMES (1.69, TT-RECON-ENG). }
function Pin10(const pPlan7: string): string;
begin
  Result := Pin9(pPlan7).Replace(' -> v9: ', ' -> v10: ').Replace('user_version 9', 'user_version 10').Replace('DL_DATASET_HOMES, ', 'DL_DATASET_HOMES, DL_FIELD_PROVENANCE, ');
end;

{ The empty trailers a schema-11 text backup adds: the schema-10 ones, then DL_GRID_VIEW_EVENTS (1.69, TT-DFM-EVENTS). }
const
  V11_TRAILERS = V10_TRAILERS + '#end DL_GRID_VIEW_EVENTS 0' + #13#10;

{ The same plan as the schema-11 build prints it: schema 11 creates DL_GRID_VIEW_EVENTS last (1.69, TT-DFM-EVENTS). }
function Pin11(const pPlan7: string): string;
begin
  Result := Pin10(pPlan7).Replace(' -> v10: ', ' -> v11: ').Replace('user_version 10', 'user_version 11').Replace('DL_FIELD_PROVENANCE, ', 'DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, ');
end;

{ The empty trailers a schema-12 text backup adds: the schema-11 ones, then DL_DATASET_ORIGINS (1.71, LOOKUPCACHE). }
const
  V12_TRAILERS = V11_TRAILERS + '#end DL_DATASET_ORIGINS 0' + #13#10;

{ The same plan as the schema-12 build prints it: schema 12 widens DL_FIELDS_INFO.DESTTABLE and creates DL_DATASET_ORIGINS last
  (1.71, LOOKUPCACHE). }
function Pin12(const pPlan7: string): string;
begin
  Result := Pin11(pPlan7).Replace(' -> v11: ', ' -> v12: ').Replace('user_version 11', 'user_version 12').Replace('DL_GRID_VIEW_EVENTS, ',
    'DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, ').Replace('create ', 'widen DL_FIELDS_INFO.DESTTABLE 35 to 68, create ');
end;

{ The empty trailers a schema-13 text backup adds: the schema-12 ones, then DL_EVENT_SIDES (2.9, FEV29-A). }
const
  V13_TRAILERS = V12_TRAILERS + '#end DL_EVENT_SIDES 0' + #13#10;

{ The same plan as the schema-13 build prints it: schema 13 creates DL_EVENT_SIDES last (2.9, FEV29-A). }
function Pin13(const pPlan7: string): string;
begin
  Result := Pin12(pPlan7).Replace(' -> v12: ', ' -> v13: ').Replace('user_version 12', 'user_version 13').Replace('DL_DATASET_ORIGINS, ', 'DL_DATASET_ORIGINS, DL_EVENT_SIDES, ');
end;

{ The empty trailers a schema-14 text backup adds: the schema-13 ones, then DL_DATASET_EVENTS (2.9, FEV29-C). }
const
  V14_TRAILERS = V13_TRAILERS + '#end DL_DATASET_EVENTS 0' + #13#10;

{ The same plan as the schema-14 build prints it: schema 14 creates DL_DATASET_EVENTS last (2.9, FEV29-C). }
function Pin14(const pPlan7: string): string;
begin
  Result := Pin13(pPlan7).Replace(' -> v13: ', ' -> v14: ').Replace('user_version 13', 'user_version 14').Replace('DL_EVENT_SIDES, ', 'DL_EVENT_SIDES, DL_DATASET_EVENTS, ');
end;

{ The same plan as the schema-15 build prints it: schema 15 adds two columns to DL_FIELDS_INFO, after those of the older schemas
  (2.15, SCHEMA315). A text backup of schema 15 has the trailers of schema 14. }
function Pin15(const pPlan7: string): string;
begin
  Result := Pin14(pPlan7).Replace(' -> v14: ', ' -> v15: ').Replace('user_version 14', 'user_version 15').Replace(
    ', add DL_DATASETS_INFO.', ', LONG_LABEL, SENSITIVE, add DL_DATASETS_INFO.');
end;
