unit DRagLint.Graph.GraphML;

{ drag-lint 2.1 (G06) -- `graph --format graphml`: the unit dependency graph as GraphML 1.0 for Gephi, yEd and Cytoscape.
  Nodes are the units, edges the referring -> defining pairs with their weight, provenance and confidence. The keys
  kind, file, line, provenance, confidence, weight and community are declared up front; a node carries kind and file
  (line and community only when known), so a tool reads the same columns whatever the graph holds. Names and paths
  are XML-escaped; nodes and edges are sorted, so one index gives one byte sequence. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.OutputEncoding;

type
  /// <summary>Collects units and links, then writes them as one GraphML document.</summary>
  /// <remarks>Not thread-safe. The writer owns its lists; the caller frees the writer.</remarks>
  TGraphMlWriter = class
  strict private
    type
      TEdge = record
        From: string;
        Target: string;
        Weight: Integer;
        Provenance: string;
        Confidence: string;
      end;
    var
      FNodes: TDictionary<string, string>; { unit name -> file }
      FEdges: TList<TEdge>;
      FCommunities: TDictionary<string, Integer>;
    procedure EmitNodes(const pEmit: TTextEmit);
    procedure EmitEdges(const pEmit: TTextEmit);
  public
    /// <summary>Constructor: makes an empty graph.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Adds one link; both ends become nodes.</summary>
    /// <param name="pFrom">Referring unit name.</param>
    /// <param name="pFromFile">Its file path; the first one given for a unit is kept.</param>
    /// <param name="pTo">Defining unit name.</param>
    /// <param name="pToFile">Its file path.</param>
    /// <param name="pWeight">Reference count.</param>
    /// <param name="pProvenance">EXTRACTED or INFERRED.</param>
    /// <param name="pConfidence">Score text, e.g. 1.00.</param>
    procedure AddLink(const pFrom, pFromFile, pTo, pToFile: string; pWeight: Integer; const pProvenance, pConfidence: string);
    /// <summary>graph --communities: lower-case unit name -> community id, written as the community of each node (-1 for a unit
    /// that is not in it). nil = the key is declared and left empty. The caller owns it and keeps it alive while the source runs.</summary>
    property Communities: TDictionary<string, Integer> read FCommunities write FCommunities;
    /// <summary>The document, piece by piece, in a fixed order.</summary>
    /// <returns>A source that may run twice with the same text.</returns>
    function Source: TTextSource;
  end;

/// <summary>Escapes text for an XML attribute or element value.</summary>
/// <param name="pText">Any text.</param>
/// <returns>pText with &amp;, &lt;, &gt;, double and single quotes as entities; control characters become spaces.</returns>
function GraphMlEscape(const pText: string): string;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults;

const
  KEY_NODE_KIND = 'kind';
  XML_HEAD = '<?xml version="1.0" encoding="UTF-8"?>'#10 +
    '<graphml xmlns="http://graphml.graphdrawing.org/xmlns">'#10 +
    '  <key id="kind" for="node" attr.name="kind" attr.type="string"/>'#10 +
    '  <key id="file" for="node" attr.name="file" attr.type="string"/>'#10 +
    '  <key id="line" for="node" attr.name="line" attr.type="int"/>'#10 +
    '  <key id="community" for="node" attr.name="community" attr.type="int"/>'#10 +
    '  <key id="weight" for="edge" attr.name="weight" attr.type="int"/>'#10 +
    '  <key id="provenance" for="edge" attr.name="provenance" attr.type="string"/>'#10 +
    '  <key id="confidence" for="edge" attr.name="confidence" attr.type="double"/>'#10 +
    '  <graph id="DragLintDeps" edgedefault="directed">'#10;
  XML_TAIL = '  </graph>'#10'</graphml>'#10;
  FIRST_PRINTABLE = ' ';

function GraphMlEscape(const pText: string): string;
var
  Ch: Char;
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    for Ch in pText do
      case Ch of
        '&': Sb.Append('&amp;');
        '<': Sb.Append('&lt;');
        '>': Sb.Append('&gt;');
        '"': Sb.Append('&quot;');
        '''': Sb.Append('&apos;');
      else
        Sb.Append(if Ch < FIRST_PRINTABLE then ' ' else Ch);
      end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

constructor TGraphMlWriter.Create;
begin
  inherited Create;
  FNodes:= TDictionary<string, string>.Create;
  FEdges:= TList<TEdge>.Create;
end;

destructor TGraphMlWriter.Destroy;
begin
  FEdges.Free;
  FNodes.Free;
  inherited Destroy;
end;

procedure TGraphMlWriter.AddLink(const pFrom, pFromFile, pTo, pToFile: string; pWeight: Integer; const pProvenance, pConfidence: string);
var
  Edge: TEdge;
begin
  if not FNodes.ContainsKey(pFrom) then FNodes.Add(pFrom, pFromFile);
  if not FNodes.ContainsKey(pTo) then FNodes.Add(pTo, pToFile);
  Edge.From:= pFrom;
  Edge.Target:= pTo;
  Edge.Weight:= pWeight;
  Edge.Provenance:= pProvenance;
  Edge.Confidence:= pConfidence;
  FEdges.Add(Edge);
end;

procedure TGraphMlWriter.EmitNodes(const pEmit: TTextEmit);
var
  Names: TArray<string>;
  Name: string;
begin
  Names:= FNodes.Keys.ToArray;
  TArray.Sort<string>(Names, TStringComparer.Ordinal);
  for Name in Names do
  begin
    var Community: Integer:= -1;
    var CommunityData: string:= '';
    if FCommunities <> nil then
    begin
      if not FCommunities.TryGetValue(Name.ToLowerInvariant, Community) then Community:= -1;
      CommunityData:= '<data key="community">' + IntToStr(Community) + '</data>';
    end;
    pEmit('    <node id="' + GraphMlEscape(Name) + '"><data key="' + KEY_NODE_KIND + '">unit</data><data key="file">' +
      GraphMlEscape(FNodes[Name]) + '</data>' + CommunityData + '</node>'#10);
  end;
end;

procedure TGraphMlWriter.EmitEdges(const pEmit: TTextEmit);
var
  Sorted: TArray<TEdge>;
  Edge: TEdge;
  Index: Integer;
begin
  Sorted:= FEdges.ToArray;
  TArray.Sort<TEdge>(Sorted, TComparer<TEdge>.Construct(
    function(const pLeft, pRight: TEdge): Integer
    begin
      Result:= CompareStr(pLeft.From, pRight.From);
      if Result = 0 then Result:= CompareStr(pLeft.Target, pRight.Target);
    end));
  Index:= 0;
  for Edge in Sorted do
  begin
    pEmit('    <edge id="e' + IntToStr(Index) + '" source="' + GraphMlEscape(Edge.From) + '" target="' + GraphMlEscape(Edge.Target) +
      '"><data key="weight">' + IntToStr(Edge.Weight) + '</data><data key="provenance">' + GraphMlEscape(Edge.Provenance) +
      '</data><data key="confidence">' + GraphMlEscape(Edge.Confidence) + '</data></edge>'#10);
    Inc(Index);
  end;
end;

function TGraphMlWriter.Source: TTextSource;
begin
  Result:= procedure(const pEmit: TTextEmit)
    begin
      pEmit(XML_HEAD);
      EmitNodes(pEmit);
      EmitEdges(pEmit);
      pEmit(XML_TAIL);
    end;
end;

end.
