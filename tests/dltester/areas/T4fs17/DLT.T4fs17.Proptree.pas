unit DLT.T4fs17.Proptree;

/// <summary>Twin of run_proptree.ps1 (Track 3 Batch 1, Task 1): the proptree verb is an index-driven RECURSIVE deep-property enumerator (flattened dotted paths such as Inner.Shade, schema proptree/2). Arms: TOuter (schema, root_type, Name / Inner / Inner.Shade, the Integer type, the class-typed Inner); TFwd resolves to the BODY of a forward-declared class; TFwdChild.Tag resolves its inherited type through the resolved ancestry edge; --refs-as-leaves keeps a referenced TComponent a LEAF while an owned TPersistent still expands; the `default` clause (has_default / default_value): bare redeclaration inherits the ancestor default, nodefault cancels it, no clause means no default, a SET default is kept whole, a conditional `stored` vetoes the default, `stored True` keeps it, plus a positive control.</summary>
/// <remarks>Twin of run_proptree.ps1; 41 labels as the runner (1:1, same labels, same conditions: the runner's failure-only arms are labels that are True exactly when their arm is not taken; `-eq`, `-contains`, `-match` compare case-insensitively; a missing JSON key is not equal to an empty string, as $null -eq ''). The fixtures PropFix.pas and DefFix.pas are the runner's verbatim, indexed into a scratch DB (TT4fDb.Guard); proptree runs in the work folder as the runner does and only stdout is parsed. The runner never starts node; the "node" tag of the slice was a keyword hit. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17ProptreeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17ProptreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  PropSrc = '''
    unit PropFix;

    interface

    type
      TInner = class(TPersistent)
      private
        FShade: Integer;
      published
        property Shade: Integer read FShade write FShade;
      end;

      TOuter = class(TPersistent)
      private
        FInner: TInner;
        FName: string;
      published
        property Inner: TInner read FInner write FInner;
        property Name: string read FName write FName;
      end;

      // Forward declaration BEFORE the real body -- the DevExpress pattern. The
      // parser emits TWO skClass symbols for TFwd (the stub 'class;' and the body).
      // proptree must resolve TFwd to the BODY (which has the property), not the
      // childless forward stub.
      TFwd = class;

      TFwdHolder = class(TPersistent)
      end;

      TFwd = class(TPersistent)
      private
        FTag: Integer;
      published
        property Tag: Integer read FTag write FTag;
      end;

      // A class that INHERITS from the forward-declared TFwd and REDECLARES its
      // inherited property with an empty signature ('property Tag;'). Resolving
      // TFwdChild.Tag's type requires the ancestry edge TFwdChild->TFwd to be
      // RESOLVED at index time. The forward-decl stub made TFwd an ambiguous
      // same-file candidate, so ResolveAncestry left the edge unresolved and the
      // inherited type came back 'unknown'. This is the regression guard.
      TFwdChild = class(TFwd)
      published
        property Tag;
      end;

      // --refs-as-leaves fixture: a referenced TComponent must be a LEAF (not expanded),
      // while an OWNED TPersistent sub-object still expands. TComp descends from
      // TComponent and carries a Caption property that would otherwise surface as
      // Ref.Caption; TRefHost has an owned TInner (expands to Owned.Shade) plus a
      // referenced TComp (Ref -- a leaf under --refs-as-leaves).
      TComp = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TRefHost = class(TComponent)
      private
        FOwned: TInner;
        FRef: TComp;
      published
        property Owned: TInner read FOwned write FOwned;
        property Ref: TComp read FRef write FRef;
      end;

    implementation

    end.
    ''';
  DefSrc = '''
    unit DefFix;

    interface

    type
      TMode = (omA, omB);

      TDefBase = class
      private
        FFlag: Boolean;
        FMode: TMode;
        FCap : string;
        FNone: Integer;
      published
        property Flag: Boolean read FFlag write FFlag default True;
        property Mode: TMode read FMode write FMode default omA;
        property Cap: string read FCap write FCap;
        property None: Integer read FNone write FNone;
      end;

      TDefChild = class(TDefBase)
      published
        property Flag;                 // bare redeclaration -- keeps TDefBase's default True
        property Mode nodefault;       // explicitly cancels the inherited default
      end;

      TOpt  = (oA, oB, oC);
      TOpts = set of TOpt;

      { Two shapes the first cut of this feature got wrong, both pervasive in the
        real VCL. Their values are only ever CONSUMED by convert-reemit, so a
        tokeniser bug here surfaces as a malformed .dfm rather than a wrong query. }
      TDefEdge = class
      private
        FAnchors: TOpts;
        FColor  : Integer;
        FKeep   : Boolean;
        FPlain  : Integer;
      published
        { A SET default contains a space, so stopping the token at the first space
          truncated it to `[oA,` -- a malformed value once it is emitted. }
        property Anchors: TOpts read FAnchors write FAnchors default [oA, oB];
        { A conditional `stored` DESTROYS the sparse-DFM premise: with ParentColor
          set, Vcl.Controls' Color is omitted regardless of its value, so absence
          does NOT mean "at the default". There is no usable default here. }
        property Color: Integer read FColor write FColor stored IsColorStored default 7;
        { `stored True` is the explicit form of the normal case and stays usable. }
        property Keep: Boolean read FKeep write FKeep stored True default True;
        { control: an ordinary default alongside the two above. }
        property Plain: Integer read FPlain write FPlain default 3;
      end;

    implementation

    end.
    ''';
  IdIndex = 'index exits 0';
  IdExit = 'proptree exits 0';
  IdParse = 'proptree --format json parses as JSON';
  IdSchema = 'schema is proptree/2';
  IdRoot = 'root_type matches TOuter';
  IdAny = 'has >=1 property';
  IdName = 'property paths contain ''Name'' (scalar)';
  IdInnerPath = 'property paths contain ''Inner'' (class)';
  IdDeep = 'property paths contain ''Inner.Shade'' (DEEP RECURSED)';
  IdShadeType = '''Inner.Shade'' type matches Integer';
  IdShadeNode = '''Inner.Shade'' node present';
  IdInnerClass = '''Inner'' node is class-typed';
  IdInnerNode = '''Inner'' node present';
  IdFwdExit = 'proptree TFwd exits 0';
  IdFwdBody = 'TFwd resolves to the BODY (has property ''Tag''), not the forward stub';
  IdTagType = '''Tag'' type matches Integer';
  IdTagNode = '''Tag'' node present';
  IdFwdParse = 'proptree TFwd --format json parses as JSON';
  IdChildType = 'TFwdChild.Tag inherited type resolves to Integer (ancestry edge resolved)';
  IdChildProp = 'TFwdChild has property ''Tag''';
  IdChildParse = 'proptree TFwdChild --format json parses as JSON';
  IdRefExpand = 'default: referenced TComp EXPANDS (Ref.Caption present)';
  IdRefLeaf = '--refs-as-leaves: Ref present as a leaf';
  IdRefNoKids = '--refs-as-leaves: NO Ref.* children (reference not expanded)';
  IdOwned = '--refs-as-leaves: owned TPersistent still expands (Owned.Shade present)';
  IdRefClass = '--refs-as-leaves: Ref node is_class_typed == false (a reference)';
  IdRefParse = 'proptree TRefHost (both modes) parse as JSON';
  IdReindex = 'default-clause: reindex exits 0';
  IdDefParse = 'default-clause: proptree parses';
  IdFlag = 'default-clause: bare redeclaration INHERITS the ancestor default (Flag=True)';
  IdMode = 'default-clause: nodefault cancels the inherited default (Mode)';
  IdCap = 'default-clause: a property with no clause has no default (Cap)';
  IdNone = 'default-clause: an ordinal with no clause has no default (None)';
  IdPositive = 'default-clause: POSITIVE CONTROL -- at least one property DOES resolve a default';
  IdEnum = 'default-clause: enum default is captured verbatim (Mode=omA)';
  IdBaseParse = 'default-clause: base proptree parses';
  IdSet = 'default-clause: a SET default is captured whole, not truncated at the space';
  IdStored = 'default-clause: `stored <fn>` vetoes the default entirely (Color)';
  IdKeep = 'default-clause: CONTROL -- `stored True` keeps its default (Keep)';
  IdPlain = 'default-clause: CONTROL -- a plain default beside them is unaffected (Plain=3)';
  IdEdgeParse = 'default-clause: edge-case proptree parses';
  NoParse = 'proptree DefFix.TDefChild did not parse';

type
  /// <summary>Owns every JSON document one run parsed.</summary>
  TDocs = class
  strict private
    FList: TObjectList<TJSONValue>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Parses a whole stdout; nil when it is not one JSON document.</summary>
    /// <param name="pText">Engine stdout.</param>
    /// <returns>The document, owned by this list; nil on a parse failure.</returns>
    function Parse(const pText: string): TJSONValue;
  end;

constructor TDocs.Create;
begin
  inherited Create;
  FList:= TObjectList<TJSONValue>.Create(True);
end;

destructor TDocs.Destroy;
begin
  FList.Free;
  inherited Destroy;
end;

function TDocs.Parse(const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText);
  if Result <> nil then
    FList.Add(Result);
end;

function Props(pDoc: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  var Arr: TJSONValue:= if pDoc <> nil then pDoc.FindValue('properties') else nil;
  if Arr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Arr) do
      Result:= Result + [V];
end;

function PathsOf(pDoc: TJSONValue): TArray<string>;
begin
  Result:= nil;
  for var P: TJSONValue in Props(pDoc) do
    Result:= Result + [C4Str(P, 'path')];
end;

function HasPath(const pPaths: TArray<string>; const pPath: string): Boolean;
begin
  Result:= False;
  for var S: string in pPaths do
    if SameText(S, pPath) then
      Exit(True);
end;

function Prop(pDoc: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= nil;
  for var P: TJSONValue in Props(pDoc) do
    if SameText(C4Str(P, 'path'), pPath) then
      Exit(P);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function IsTrue(pNode: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pNode <> nil) and (pNode.FindValue(pKey) is TJSONTrue);
end;

function IsFalse(pNode: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pNode <> nil) and (pNode.FindValue(pKey) is TJSONFalse);
end;

/// <summary>PowerShell `$node.key -eq 'want'`: a missing or null key is not equal to anything.</summary>
function KeyIs(pNode: TJSONValue; const pKey, pWant: string): Boolean;
begin
  Result:= False;
  if pNode = nil then
    Exit;
  var V: TJSONValue:= pNode.FindValue(pKey);
  Result:= (V <> nil) and (V is not TJSONNull) and SameText(V.Value, pWant);
end;

function TypeMatches(pNode: TJSONValue): Boolean;
begin
  Result:= (pNode <> nil) and Rx(C4Str(pNode, 'type'), 'Integer');
end;

procedure TDLT4fs17ProptreeTest.SetupFixture;  // dl:ok cyclomatic-complexity@e43b -- REVIEWED 2026-12-09 DTEST4F: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-proptree');
  var Docs: TDocs:= TDocs.Create;
  try
    Fx.Put('fixture\PropFix.pas', PropSrc + #10);
    var Db: string:= TT4fDb.Guard(Fx.P('propfix.sqlite'));
    var Pt: TFunc<string, TArray<string>, TDLProcResult>:= function(pQname: string; pExtra: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['proptree', '--qname', pQname];
        A:= A + pExtra + ['--format', 'json', '--db', Db];
        Result:= TT3.Go(Fx, A);
      end;
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(IdIndex, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode) + '; ' + Ix.Both);

    var Raw: TDLProcResult:= Pt('PropFix.TOuter', []);
    FRec.Add(IdExit, Raw.ExitCode = 0, 'exit=' + IntToStr(Raw.ExitCode));
    var Tree: TJSONValue:= Docs.Parse(Raw.StdOut);
    FRec.Add(IdParse, Tree <> nil, Raw.StdOut);
    var Paths: TArray<string>:= PathsOf(Tree);
    var Shown: string:= 'paths=' + string.Join(', ', Paths);
    FRec.Add(IdSchema, (Tree <> nil) and SameText(C4Str(Tree, 'schema'), 'proptree/2'), 'schema=' + C4Str(Tree, 'schema'));
    FRec.Add(IdRoot, (Tree <> nil) and Rx(C4Str(Tree, 'root_type'), 'TOuter'), 'root_type=' + C4Str(Tree, 'root_type'));
    FRec.Add(IdAny, (Tree <> nil) and (Length(Paths) >= 1), Shown);
    FRec.Add(IdName, (Tree <> nil) and HasPath(Paths, 'Name'), Shown);
    FRec.Add(IdInnerPath, (Tree <> nil) and HasPath(Paths, 'Inner'), Shown);
    FRec.Add(IdDeep, (Tree <> nil) and HasPath(Paths, 'Inner.Shade'), Shown);
    var Shade: TJSONValue:= Prop(Tree, 'Inner.Shade');
    FRec.Add(IdShadeType, (Tree <> nil) and TypeMatches(Shade), 'type=' + C4Str(Shade, 'type'));
    FRec.Add(IdShadeNode, (Tree <> nil) and (Shade <> nil));
    var Inner: TJSONValue:= Prop(Tree, 'Inner');
    FRec.Add(IdInnerClass, (Tree <> nil) and IsTrue(Inner, 'is_class_typed'));
    FRec.Add(IdInnerNode, (Tree <> nil) and (Inner <> nil));

    // forward-declaration resolution
    var Fwd: TDLProcResult:= Pt('PropFix.TFwd', []);
    FRec.Add(IdFwdExit, Fwd.ExitCode = 0, 'exit=' + IntToStr(Fwd.ExitCode));
    var FwdTree: TJSONValue:= Docs.Parse(Fwd.StdOut);
    var FwdPaths: TArray<string>:= PathsOf(FwdTree);
    var Tag: TJSONValue:= Prop(FwdTree, 'Tag');
    FRec.Add(IdFwdBody, (FwdTree <> nil) and HasPath(FwdPaths, 'Tag'), 'paths=' + string.Join(', ', FwdPaths));
    FRec.Add(IdTagType, (FwdTree <> nil) and TypeMatches(Tag), 'type=' + C4Str(Tag, 'type'));
    FRec.Add(IdTagNode, (FwdTree <> nil) and (Tag <> nil));
    FRec.Add(IdFwdParse, FwdTree <> nil, Fwd.StdOut);

    // inherited from a forward-declared class
    var Fc: TDLProcResult:= Pt('PropFix.TFwdChild', []);
    var FcTree: TJSONValue:= Docs.Parse(Fc.StdOut);
    var FcTag: TJSONValue:= Prop(FcTree, 'Tag');
    FRec.Add(IdChildType, (FcTree <> nil) and TypeMatches(FcTag), 'type=' + C4Str(FcTag, 'type'));
    FRec.Add(IdChildProp, (FcTree <> nil) and (FcTag <> nil), 'paths=' + string.Join(', ', PathsOf(FcTree)));
    FRec.Add(IdChildParse, FcTree <> nil, Fc.StdOut);

    // --refs-as-leaves
    var DefRaw: TDLProcResult:= Pt('PropFix.TRefHost', []);
    var RefRaw: TDLProcResult:= Pt('PropFix.TRefHost', ['--refs-as-leaves']);
    var DefTree: TJSONValue:= Docs.Parse(DefRaw.StdOut);
    var RefTree: TJSONValue:= Docs.Parse(RefRaw.StdOut);
    var Both: Boolean:= (DefTree <> nil) and (RefTree <> nil);
    var DefPaths: TArray<string>:= PathsOf(DefTree);
    var RefPaths: TArray<string>:= PathsOf(RefTree);
    FRec.Add(IdRefExpand, Both and HasPath(DefPaths, 'Ref.Caption'), 'paths=' + string.Join(', ', DefPaths));
    FRec.Add(IdRefLeaf, Both and HasPath(RefPaths, 'Ref'), 'paths=' + string.Join(', ', RefPaths));
    var Kids: Integer:= 0;
    for var S: string in RefPaths do
      if S.StartsWith('Ref.', True) then
        Inc(Kids);
    FRec.Add(IdRefNoKids, Both and (Kids = 0), 'paths=' + string.Join(', ', RefPaths));
    FRec.Add(IdOwned, Both and HasPath(RefPaths, 'Owned.Shade'), 'paths=' + string.Join(', ', RefPaths));
    var RefNode: TJSONValue:= Prop(RefTree, 'Ref');
    // the runner prints this check only when the Ref node exists
    FRec.Add(IdRefClass, (not Both) or (RefNode = nil) or IsFalse(RefNode, 'is_class_typed'));
    FRec.Add(IdRefParse, Both);

    // the `default` clause
    Fx.Put('fixture\DefFix.pas', DefSrc + #10);
    var Idx2: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(IdReindex, Idx2.ExitCode = 0, Idx2.Both);
    var DefDoc: TJSONValue:= Docs.Parse(Pt('DefFix.TDefChild', []).StdOut);
    FRec.Add(IdDefParse, DefDoc <> nil);
    if DefDoc <> nil then
    begin
      var PCap: TJSONValue:= Prop(DefDoc, 'Cap');
      var PNone: TJSONValue:= Prop(DefDoc, 'None');
      var PFlag: TJSONValue:= Prop(DefDoc, 'Flag');
      var PMode: TJSONValue:= Prop(DefDoc, 'Mode');
      FRec.Add(IdFlag, IsTrue(PFlag, 'has_default') and KeyIs(PFlag, 'default_value', 'True'));
      FRec.Add(IdMode, IsFalse(PMode, 'has_default') and KeyIs(PMode, 'default_value', ''));
      FRec.Add(IdCap, IsFalse(PCap, 'has_default'));
      FRec.Add(IdNone, IsFalse(PNone, 'has_default'));
      var AnyDefault: Integer:= 0;
      for var P: TJSONValue in Props(DefDoc) do
        if IsTrue(P, 'has_default') then
          Inc(AnyDefault);
      FRec.Add(IdPositive, AnyDefault >= 1, 'count=' + IntToStr(AnyDefault));
    end
    else
    begin
      FRec.Add(IdFlag, False, NoParse);
      FRec.Add(IdMode, False, NoParse);
      FRec.Add(IdCap, False, NoParse);
      FRec.Add(IdNone, False, NoParse);
      FRec.Add(IdPositive, False, NoParse);
    end;

    var BaseDoc: TJSONValue:= Docs.Parse(Pt('DefFix.TDefBase', []).StdOut);
    FRec.Add(IdBaseParse, BaseDoc <> nil);
    var BMode: TJSONValue:= Prop(BaseDoc, 'Mode');
    FRec.Add(IdEnum, (BaseDoc <> nil) and IsTrue(BMode, 'has_default') and KeyIs(BMode, 'default_value', 'omA'));

    var EdgeDoc: TJSONValue:= Docs.Parse(Pt('DefFix.TDefEdge', []).StdOut);
    FRec.Add(IdEdgeParse, EdgeDoc <> nil);
    var EAnchors: TJSONValue:= Prop(EdgeDoc, 'Anchors');
    var EColor: TJSONValue:= Prop(EdgeDoc, 'Color');
    var EKeep: TJSONValue:= Prop(EdgeDoc, 'Keep');
    var EPlain: TJSONValue:= Prop(EdgeDoc, 'Plain');
    FRec.Add(IdSet, (EdgeDoc <> nil) and IsTrue(EAnchors, 'has_default') and KeyIs(EAnchors, 'default_value', '[oA, oB]'));
    FRec.Add(IdStored, (EdgeDoc <> nil) and IsFalse(EColor, 'has_default') and KeyIs(EColor, 'default_value', ''));
    FRec.Add(IdKeep, (EdgeDoc <> nil) and IsTrue(EKeep, 'has_default') and KeyIs(EKeep, 'default_value', 'True'));
    FRec.Add(IdPlain, (EdgeDoc <> nil) and IsTrue(EPlain, 'has_default') and KeyIs(EPlain, 'default_value', '3'));
  finally
    Docs.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs17ProptreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17ProptreeTest.T1S17ProptreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17ProptreeCheck', [IdIndex, IdExit, IdParse, IdSchema, IdRoot, IdAny, IdName, IdInnerPath, IdDeep, IdShadeType, IdShadeNode, IdInnerClass, IdInnerNode,
    IdFwdExit, IdFwdBody, IdTagType, IdTagNode, IdFwdParse, IdChildType, IdChildProp, IdChildParse, IdRefExpand, IdRefLeaf, IdRefNoKids, IdOwned, IdRefClass, IdRefParse,
    IdReindex, IdDefParse, IdFlag, IdMode, IdCap, IdNone, IdPositive, IdEnum, IdBaseParse, IdSet, IdStored, IdKeep, IdPlain, IdEdgeParse]);
  TDUnitX.RegisterTestFixture(TDLT4fs17ProptreeTest);

end.
