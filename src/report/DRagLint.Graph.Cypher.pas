unit DRagLint.Graph.Cypher;

// ---------------------------------------------------------------------------
// graph --format cypher: the graphify node-link document as Cypher statements
// for Neo4j or FalkorDB. No driver, no network: the user pastes or pipes the file.
// ---------------------------------------------------------------------------

interface

/// <summary>Turns one graphify node-link document into Cypher: one MERGE per node, one MATCH + MERGE per relationship, one statement per line.</summary>
/// <param name="pGraphJson">The text TGraphifyExport.RenderTo writes ("nodes" and "links" arrays).</param>
/// <returns>ASCII text, lines end with CRLF. Node labels: Unit (a file: unit, program, library, package), Class (a type), Routine, Text (a document or a section of one), Symbol (anything else, also external names).
/// Relationships: USES (imports), INHERITS, CALLS, MENTIONS (a text names a unit or symbol), CONTAINS, HAS_METHOD, CASE_OF. Each carries provenance (the index's own confidence word),
/// confidence (EXTRACTED | INFERRED | AMBIGUOUS) and weight. Same input, same bytes.</returns>
/// <exception cref="EJSONException">Raised when pGraphJson is not a JSON object.</exception>
/// <remarks>Strings are written in single quotes with the backslash, the quote, line ends and every character above 126 escaped (\uXXXX), so a name holding ' or \ cannot end the string.</remarks>
function GraphifyToCypher(const pGraphJson: string): string;

/// <summary>Quotes one value as a Cypher single-quoted string literal.</summary>
/// <param name="pText">Any text; may hold quotes, backslashes, line ends or non-ASCII characters.</param>
/// <returns>The literal with its quotes, ASCII only.</returns>
function CypherQuote(const pText: string): string;  // dl:ok unused-public-symbol@74c6 -- REVIEWED 2026-12-21 v210 INTLINT: public so the DLTester area DLT.V210g07.Cypher can call it; the index covers drag-lint.dproj only, not the test project

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.StrUtils, System.Generics.Collections;

const
  UNIT_KINDS: array[0..4] of string = ('file', 'unit', 'program', 'library', 'package');
  TYPE_KINDS: array[0..5] of string = ('class', 'interface', 'record', 'enum', 'type', 'classref');
  ROUTINE_KINDS: array[0..6] of string = ('procedure', 'function', 'method', 'constructor', 'destructor', 'initialization',
    'finalization');
  RELATIONS: array[0..6] of string = ('imports', 'inherits', 'calls', 'references', 'contains', 'method', 'case_of');
  RELATION_TYPES: array[0..6] of string = ('USES', 'INHERITS', 'CALLS', 'MENTIONS', 'CONTAINS', 'HAS_METHOD', 'CASE_OF');
  LAST_PLAIN_CHAR = 126;
  FIRST_PLAIN_CHAR = 32;
  ESCAPE_HEX_DIGITS = 4;

function CypherQuote(const pText: string): string;
begin
  var Builder: TStringBuilder:= TStringBuilder.Create;
  try
    Builder.Append('''');
    for var C: Char in pText do
      case C of
        '\': Builder.Append('\\');
        '''': Builder.Append('\''');
        #10: Builder.Append('\n');
        #13: Builder.Append('\r');
        #9: Builder.Append('\t');
      else
        if (Ord(C) < FIRST_PLAIN_CHAR) or (Ord(C) > LAST_PLAIN_CHAR) then Builder.Append('\u').Append(IntToHex(Ord(C), ESCAPE_HEX_DIGITS))
        else Builder.Append(C);
      end;
    Builder.Append('''');
    Result:= Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function LabelOf(const pKind, pFileType: string): string;
begin
  if MatchText(pKind, UNIT_KINDS) then Result:= 'Unit'
  else if (pFileType = 'document') or StartsText('doc-', pKind) then Result:= 'Text'
  else if MatchText(pKind, TYPE_KINDS) then Result:= 'Class'
  else if MatchText(pKind, ROUTINE_KINDS) then Result:= 'Routine'
  else Result:= 'Symbol';
end;

function StringOf(const pObject: TJSONObject; const pName: string): string;
begin
  if not pObject.TryGetValue<string>(pName, Result) then Result:= '';
end;

{ The line number of "L42"; 0 = no location. }
function LineOf(const pLocation: string): Integer;
begin
  Result:= if StartsStr('L', pLocation) then StrToIntDef(Copy(pLocation, 2, MaxInt), 0) else 0;
end;

{ The label of a node by id; a link end outside the node list reads as Symbol. }
function KnownLabel(const pLabels: TDictionary<string, string>; const pId: string): string;
begin
  if not pLabels.TryGetValue(pId, Result) then Result:= 'Symbol';
end;

function RelationType(const pRelation: string): string;
begin
  var At: Integer:= IndexText(pRelation, RELATIONS);
  Result:= if At >= 0 then RELATION_TYPES[At] else UpperCase(pRelation);
end;

function GraphifyToCypher(const pGraphJson: string): string;
const
  EOL = #13#10;
begin
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pGraphJson);
  if Root is not TJSONObject then
  begin
    Root.Free;
    raise EJSONException.Create('graph --format cypher: the graph document is not a JSON object');
  end;
  var Labels: TDictionary<string, string>:= TDictionary<string, string>.Create;
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    var Nodes: TJSONArray:= (Root as TJSONObject).GetValue<TJSONArray>('nodes');
    var Links: TJSONArray:= (Root as TJSONObject).GetValue<TJSONArray>('links');
    Text.Append('// drag-lint graph --format cypher: paste into cypher-shell / the FalkorDB console; one statement per line').Append(EOL);
    for var Item: TJSONValue in Nodes do
    begin
      var Node: TJSONObject:= Item as TJSONObject;
      var Id: string:= StringOf(Node, 'id');
      var Kind: string:= StringOf(Node, 'dl_kind');
      var NodeLabel: string:= LabelOf(Kind, StringOf(Node, 'file_type'));
      Labels.AddOrSetValue(Id, NodeLabel);
      Text.Append('MERGE (n:').Append(NodeLabel).Append(' {id: ').Append(CypherQuote(Id)).Append('}) SET n.name = ')
        .Append(CypherQuote(StringOf(Node, 'label'))).Append(', n.kind = ').Append(CypherQuote(Kind)).Append(', n.qname = ')
        .Append(CypherQuote(StringOf(Node, 'dl_qname'))).Append(', n.file = ').Append(CypherQuote(StringOf(Node, 'source_file')))
        .Append(', n.line = ').Append(LineOf(StringOf(Node, 'source_location'))).Append(', n.external = ')
        .Append(if Node.GetValue('external') <> nil then 'true' else 'false');
      var Community: Integer;
      if Node.TryGetValue<Integer>('community', Community) then Text.Append(', n.community = ').Append(Community);
      Text.Append(';').Append(EOL);
    end;
    for var Item: TJSONValue in Links do
    begin
      var Link: TJSONObject:= Item as TJSONObject;
      var FromId: string:= StringOf(Link, 'source');
      var ToId: string:= StringOf(Link, 'target');
      var Weight: Integer:= 1;
      Link.TryGetValue<Integer>('weight', Weight);
      Text.Append('MATCH (a:').Append(KnownLabel(Labels, FromId)).Append(' {id: ').Append(CypherQuote(FromId))
        .Append('}), (b:').Append(KnownLabel(Labels, ToId)).Append(' {id: ').Append(CypherQuote(ToId))
        .Append('}) MERGE (a)-[r:').Append(RelationType(StringOf(Link, 'relation'))).Append(']->(b) SET r.provenance = ')
        .Append(CypherQuote(StringOf(Link, 'dl_confidence'))).Append(', r.confidence = ').Append(CypherQuote(StringOf(Link, 'confidence')))
        .Append(', r.weight = ').Append(Weight).Append(';').Append(EOL);
    end;
    Result:= Text.ToString;
  finally
    Text.Free;
    Labels.Free;
    Root.Free;
  end;
end;

end.
