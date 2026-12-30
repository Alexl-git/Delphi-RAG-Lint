unit DRagLint.V151.DFMB.Support;

{ Wave v151 lane DFMB -- helpers of DRagLint.V151.DFMB (private to the lane).
  A small text-form-file reader (object tree + properties with line numbers) and
  the six data-binding checks that run over it. A binary form file is read as its text. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Lint.Config
  , DRagLint.V151.Dfm.Common
  ;

type
  /// <summary>One object / inherited / inline block of a text form file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.DFMB.Support.pas) ?, DRagLint.V151.DFMB.Support.ParseHeader (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.TDfmModel.Add (DRagLint.V151.DFMB.Support.pas) ?, DRagLint.V151.DFMB.Support.TDfmModel.Create (DRagLint.V151.DFMB.Support.pas) ?, DRagLint.V151.DFMB.Support.TDfmModel.Find (DRagLint.V151.DFMB.Support.pas) ? (+49 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.ParamArray.Prepare, DRagLint.Index.RepoCopy, DRagLint.V151.DFMB.Support, DRagLint.V154.DFM, DRagLint.V154.DFM.Support, DRagLint.V156.DFMR.Support, DRagLint.V230.LabelFocus, DRagLint.V290.NewaActiveData</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmObj = class
  strict private
    FObjName: string;
    FClsName: string;
    FLine   : Integer;
    FParent : TDfmObj;
    FProps  : TList<TDfmProp>;
    FKids   : TObjectList<TDfmObj>;
  public
    /// <summary>Component name ('' never; the form file always names it).</summary>
    property ObjName: string read FObjName write FObjName;
    /// <summary>Declared class name, e.g. TDBEdit.</summary>
    property ClsName: string read FClsName write FClsName;
    /// <summary>1-based line of the object header.</summary>
    property Line: Integer read FLine write FLine;
    /// <summary>Enclosing object, or nil for the form itself.</summary>
    property Parent: TDfmObj read FParent write FParent;
    /// <summary>Properties in file order.</summary>
    property Props: TList<TDfmProp> read FProps;
    /// <summary>Nested objects (owned).</summary>
    property Kids: TObjectList<TDfmObj> read FKids;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.ParseHeader (DRagLint.V151.DFMB.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FProps, FKids</para>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Destroy"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Has"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.IndexOfProp"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FKids, FProps</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Has"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.IndexOfProp"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Val"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Index of the property AName (case-insensitive).</summary>
    /// <param name="AName">Property name; dotted for sub-properties.</param>
    /// <returns>Index into Props, or -1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.BindFieldLine (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckMasterFields (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckRequired (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.TDfmObj.Has (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.TDfmObj.Val (DRagLint.V151.DFMB.Support.pas) (+5 more)</para>
    /// <para>Calls: System.Generics.Collections.TList.GetItem, System.SysUtils.SameText/2</para>
    /// <para>Returns: 0 to Props.Count - 1 do; -1</para>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Destroy"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Has"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndexOfProp(const AName: string): Integer;
    /// <summary>Raw value of a property.</summary>
    /// <param name="AName">Property name.</param>
    /// <returns>The value text, '' when the property is absent.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.BindField (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.BindSource (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckCircular.Visit (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckDupBinding (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckMasterFields (DRagLint.V151.DFMB.Support.pas) (+17 more)</para>
    /// <para>Calls: DRagLint.V151.DFMB.Support.TDfmObj.IndexOfProp, System.Generics.Collections.TList.GetItem</para>
    /// <para>Returns: if I &lt; 0 then ''</para>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.IndexOfProp"/>
    /// <seealso cref="System.Generics.Collections.TList.GetItem"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Destroy"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Has"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Val(const AName: string): string;
    /// <summary>True when the property is present.</summary>
    /// <param name="AName">Property name.</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: IndexOfProp(AName) &gt;= 0.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.CheckRequired (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.DataSetOfField (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.EntersByGrid (DRagLint.V151.DFMB.Support.pas), DRagLint.V154.DFM.CheckAccelerators (DRagLint.V154.DFM.pas), DRagLint.V154.DFM.CheckActionOnClick (DRagLint.V154.DFM.pas) (+10 more)</para>
    /// <para>Calls: DRagLint.V151.DFMB.Support.TDfmObj.IndexOfProp</para>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.IndexOfProp"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Destroy"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmObj.Val"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Has(const AName: string): Boolean;
  end;

  /// <summary>The parsed text form file; owns every object.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.DFMB.Support.TDfmBChecker.Run (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.TDfmModel.Parse (DRagLint.V151.DFMB.Support.pas), DRagLint.V154.DFM.TV154DFMRules.CheckDfm (DRagLint.V154.DFM.pas), DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas), DRagLint.V230.LabelFocus.TV230LabelFocusRules.CheckDfm (DRagLint.V230.LabelFocus.pas) (+11 more)</para>
  /// <para>Used in units: DRagLint.V151.DFMB.Support, DRagLint.V154.DFM, DRagLint.V156.DFMR, DRagLint.V156.DFMR.Support, DRagLint.V230.LabelFocus, DRagLint.V290.NewaActiveData</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmModel = class
  strict private
    FRoots: TObjectList<TDfmObj>;
    FAll  : TList<TDfmObj>;
    FByName: TDictionary<string, TDfmObj>;
  public
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.TDfmModel.Parse (DRagLint.V151.DFMB.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectList.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FRoots, FAll, FByName</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectList.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Add"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FByName, FAll, FRoots</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Add"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Find"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Parse"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Parses the text of a form file.</summary>
    /// <param name="AText">The file text.</param>
    /// <returns>The model; owned by the caller. Never nil; empty for a binary form.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.TDfmBChecker.Run (DRagLint.V151.DFMB.Support.pas), DRagLint.V154.DFM.TV154DFMRules.CheckDfm (DRagLint.V154.DFM.pas), DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas), DRagLint.V230.LabelFocus.TV230LabelFocusRules.CheckDfm (DRagLint.V230.LabelFocus.pas), DRagLint.V290.NewaActiveData.CheckActiveData (DRagLint.V290.NewaActiveData.pas)</para>
    /// <para>Calls: Copy, DRagLint.V151.DFMB.Support.ParseHeader, DRagLint.V151.DFMB.Support.ScanSegment, DRagLint.V151.DFMB.Support.StartsWordCI, DRagLint.V151.DFMB.Support.TDfmModel.Add, DRagLint.V151.DFMB.Support.TDfmModel.Create, Pos, System.Classes.TStringList.Create/0, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount (+9 more)</para>
    /// <para>Returns: TDfmModel.Create</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 62 lines (full implementation)</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.DFMB.Support.ParseHeader"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.ScanSegment"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.StartsWordCI"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Add"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Parse(const AText: string): TDfmModel; static;
    /// <summary>Every object in file order (not owned).</summary>
    property All: TList<TDfmObj> read FAll;
    /// <summary>Looks a component up by name, anywhere in the file.</summary>
    /// <param name="AName">Component name (case-insensitive).</param>
    /// <returns>The object or nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.CheckCircular.Visit (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckRequired (DRagLint.V151.DFMB.Support.pas), DRagLint.V151.DFMB.Support.CheckTypeMismatch (DRagLint.V151.DFMB.Support.pas), DRagLint.V154.DFM.CheckActionOnClick (DRagLint.V154.DFM.pas), DRagLint.V154.DFM.CheckBarLinks (DRagLint.V154.DFM.pas) (+1 more)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
    /// <para>Returns: nil</para>
    /// <para>Reads: FByName</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Add"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Find(const AName: string): TDfmObj;
    /// <summary>Adds an object under AParent (nil = root).</summary>
    /// <param name="AObj">The object; ownership passes to the model.</param>
    /// <param name="AParent">Enclosing object or nil.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DFMB.Support.TDfmModel.Parse (DRagLint.V151.DFMB.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TList.Add, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FRoots, FAll, FByName</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Create"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.TDfmModel.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Add(AObj, AParent: TDfmObj);
  end;

  /// <summary>Runs the lane's checks over one form file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.DFMB.TV151DFMBRules.CheckDfm (DRagLint.V151.DFMB.pas)</para>
  /// <para>Used in units: DRagLint.V151.DFMB</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmBChecker = class
  public
    /// <summary>Runs every wanted check.</summary>
    /// <param name="ACfg">Run configuration (severity, policy table).</param>
    /// <param name="ADfmPath">The form file; read from disk.</param>
    /// <param name="AWants">Predicate: does this run report the rule id.</param>
    /// <returns>Findings located in ADfmPath.</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V151.DFMB.TV151DFMBRules.CheckDfm (DRagLint.V151.DFMB.pas)</para>
    /// <para>Calls: AWants, DRagLint.Core.FormText.ReadFormBytes, DRagLint.Lint.Config.TLintConfig.ApplySeverity, DRagLint.Lint.Linter.DfmCredentialFindings, DRagLint.V151.DFMB.Support.CheckCircular, DRagLint.V151.DFMB.Support.CheckDisallowed, DRagLint.V151.DFMB.Support.CheckDupBinding, DRagLint.V151.DFMB.Support.CheckMasterFields, DRagLint.V151.DFMB.Support.CheckRequired, DRagLint.V151.DFMB.Support.CheckTypeMismatch (+7 more)</para>
    /// <para>Returns: nil; Found.ToArray</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.FormText.ReadFormBytes"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ApplySeverity"/>
    /// <seealso cref="DRagLint.Lint.Linter.DfmCredentialFindings"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.CheckCircular"/>
    /// <seealso cref="DRagLint.V151.DFMB.Support.CheckDisallowed"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Run(const ACfg: TLintConfig; const ADfmPath: string;
      const AWants: TFunc<string, Boolean>): TArray<TLintFinding>; static;
  end;

const
  RULE_CIRCULAR  = 'dfm-circular-datasource';
  RULE_DUPBIND   = 'dfm-duplicate-binding';
  RULE_MASTER    = 'dfm-master-without-fields';
  RULE_TYPEMISM  = 'dfm-control-field-type-mismatch';
  RULE_REQUIRED  = 'dfm-required-field-without-control';  // dl:ok duplicate-global-decl@ca32 -- v167 LOOPZERO-DL: RULE_REQUIRED is a per-rule-family constant: each lane support unit names its own rule id
  RULE_DISALLOW  = 'disallowed-dfm-property';
  RULE_CREDENTIAL = 'dfm-hardcoded-credential';  // dl:ok hardcoded-credential@65ed -- REVIEWED 2026-12-25: the id of a rule, no secret
  /// <summary>First bytes of a binary form file; one that cannot be converted is not read.</summary>
  BINARY_FORM_MAGIC = 'TPF0';

implementation

uses
  System.Classes
  , System.IOUtils
  , System.StrUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , TreeSitter
  , DRagLint.Core.Encoding
  , DRagLint.LSP.SyntaxTree
  , DRagLint.Core.FormText  { 2.7: a binary form as its text }
  , DRagLint.Lint.Linter
  ;

{ ---------------------------------------------------------------- model }

constructor TDfmObj.Create;
begin
  inherited Create;
  FProps:= TList<TDfmProp>.Create;
  FKids:= TObjectList<TDfmObj>.Create(True);
end;

destructor TDfmObj.Destroy;
begin
  FKids.Free;
  FProps.Free;
  inherited Destroy;
end;

function TDfmObj.IndexOfProp(const AName: string): Integer;
begin
  for Result:= 0 to Props.Count - 1 do
    if SameText(Props[Result].Name, AName) then Exit;
  Result:= -1;
end;

function TDfmObj.Val(const AName: string): string;
var
  I: Integer;
begin
  I:= IndexOfProp(AName);
  Result:= if I < 0 then '' else Props[I].Value;
end;

function TDfmObj.Has(const AName: string): Boolean;
begin
  Result:= IndexOfProp(AName) >= 0;
end;

constructor TDfmModel.Create;
begin
  inherited Create;
  FRoots:= TObjectList<TDfmObj>.Create(True);
  FAll:= TList<TDfmObj>.Create;
  FByName:= TDictionary<string, TDfmObj>.Create;
end;

destructor TDfmModel.Destroy;
begin
  FByName.Free;
  FAll.Free;
  FRoots.Free;
  inherited Destroy;
end;

procedure TDfmModel.Add(AObj, AParent: TDfmObj);
begin
  AObj.Parent:= AParent;
  if AParent = nil then FRoots.Add(AObj) else AParent.Kids.Add(AObj);
  FAll.Add(AObj);
  FByName.AddOrSetValue(LowerCase(AObj.ObjName), AObj);
end;

function TDfmModel.Find(const AName: string): TDfmObj;
begin
  if not FByName.TryGetValue(LowerCase(Trim(AName)), Result) then Result:= nil;
end;

{ Scans one segment of a value, updating the bracket depth and the string state;
  returns True when the segment ends with a concatenation '+' outside a string. }
function ScanSegment(const ASeg: string; var ADepth: Integer; var AInStr: Boolean): Boolean;
var
  I   : Integer;
  Last: Char;
begin
  Last:= ' ';
  for I:= 1 to Length(ASeg) do
  begin
    if ASeg[I] = '''' then AInStr:= not AInStr
    else if not AInStr then
      case ASeg[I] of
        '(', '<', '{', '[': Inc(ADepth);
        ')', '>', '}', ']': Dec(ADepth);
      end;
    if (ASeg[I] <> ' ') and (ASeg[I] <> #9) then Last:= ASeg[I];
  end;
  Result:= (not AInStr) and (Last = '+');
end;

function StartsWordCI(const ALine, AWord: string): Boolean;
begin
  Result:= (Length(ALine) > Length(AWord)) and SameText(Copy(ALine, 1, Length(AWord)), AWord)
    and CharInSet(ALine[Length(AWord) + 1], [' ', #9]);
end;

{ Parses 'object Name: TClass [n]' (also inherited / inline) into AObj. }
function ParseHeader(const ALine: string; ALineNo: Integer; out AObj: TDfmObj): Boolean;
var
  Rest, NamePart, ClsPart: string;
  P: Integer;
begin
  Result:= False;
  AObj:= nil;
  P:= Pos(' ', ALine);
  if P = 0 then Exit;
  Rest:= Trim(Copy(ALine, P + 1, MaxInt));
  P:= Pos(':', Rest);
  if P = 0 then
  begin
    NamePart:= Rest;
    ClsPart:= '';
  end
  else
  begin
    NamePart:= Trim(Copy(Rest, 1, P - 1));
    ClsPart:= Trim(Copy(Rest, P + 1, MaxInt));
    P:= Pos(' ', ClsPart);
    if P > 0 then ClsPart:= Copy(ClsPart, 1, P - 1);
  end;
  AObj:= TDfmObj.Create;
  AObj.ObjName:= NamePart;
  AObj.ClsName:= ClsPart;
  AObj.Line:= ALineNo;
  Result:= True;
end;

class function TDfmModel.Parse(const AText: string): TDfmModel;
var
  Lines  : TStringList;
  I, EqP : Integer;
  Raw, T : string;
  Stack  : TList<TDfmObj>;
  Obj    : TDfmObj;
  Prop   : TDfmProp;
  Depth  : Integer;
  InStr  : Boolean;
  More   : Boolean;
begin
  Result:= TDfmModel.Create;
  if StartsStr(BINARY_FORM_MAGIC, AText) then Exit;
  Lines:= TStringList.Create;
  Stack:= TList<TDfmObj>.Create;
  try
    Lines.Text:= AText;
    I:= 0;
    while I < Lines.Count do
    begin
      Raw:= Lines[I];
      T:= Trim(Raw);
      Inc(I);
      if T = '' then Continue;
      if StartsWordCI(T, 'object') or StartsWordCI(T, 'inherited') or StartsWordCI(T, 'inline') then
      begin
        if ParseHeader(T, I, Obj) then
        begin
          if Stack.Count > 0 then Result.Add(Obj, Stack.Last) else Result.Add(Obj, nil);
          Stack.Add(Obj);
        end;
        Continue;
      end;
      if SameText(T, 'end') then
      begin
        if Stack.Count > 0 then Stack.Delete(Stack.Count - 1);
        Continue;
      end;
      EqP:= Pos('=', T);
      if (EqP = 0) or (Stack.Count = 0) then Continue;
      Prop.Name:= Trim(Copy(T, 1, EqP - 1));
      Prop.Value:= Trim(Copy(T, EqP + 1, MaxInt));
      Prop.Line:= I;
      Prop.Col:= Length(Raw) - Length(TrimLeft(Raw)) + 1;
      Depth:= 0;
      InStr:= False;
      { the designer starts a long string on the line after '=' }
      More:= ScanSegment(Prop.Value, Depth, InStr) or (Prop.Value = '');
      while ((Depth > 0) or More) and (I < Lines.Count) do
      begin
        T:= Trim(Lines[I]);
        Inc(I);
        Prop.Value:= Prop.Value + #10 + T;
        More:= ScanSegment(T, Depth, InStr);
      end;
      Stack.Last.Props.Add(Prop);
    end;
  finally
    Stack.Free;
    Lines.Free;
  end;
end;

{ ---------------------------------------------------------------- helpers }

{ 'abc' -> abc (single simple literal); other values unchanged. }
function Unq(const AValue: string): string;
begin
  Result:= Trim(AValue);
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
    Result:= StringReplace(Copy(Result, 2, Length(Result) - 2), '''''', '''', [rfReplaceAll]);
end;

function IsFalse(const AValue: string): Boolean;
begin
  Result:= SameText(Trim(AValue), 'False');
end;

function IsTrue(const AValue: string): Boolean;
begin
  Result:= SameText(Trim(AValue), 'True');
end;

function HasPart(const AClass: string; const AParts: array of string): Boolean;
var
  S: string;
begin
  for S in AParts do
    if ContainsText(AClass, S) then Exit(True);
  Result:= False;
end;

{ The data source / field a data-aware control names; both flat and DataBinding.* spellings. }
function BindSource(const AObj: TDfmObj): string;
begin
  Result:= Unq(AObj.Val('DataSource'));
  if Result = '' then Result:= Unq(AObj.Val('DataBinding.DataSource'));
end;

function BindField(const AObj: TDfmObj): string;
begin
  Result:= Unq(AObj.Val('DataField'));
  if Result = '' then Result:= Unq(AObj.Val('DataBinding.DataField'));
end;

function BindFieldLine(const AObj: TDfmObj): Integer;
var
  I: Integer;
begin
  I:= AObj.IndexOfProp('DataField');
  if I < 0 then I:= AObj.IndexOfProp('DataBinding.DataField');
  Result:= if I < 0 then AObj.Line else AObj.Props[I].Line;
end;

function NewFinding(const ACfg: TLintConfig; const ARule, AFile, ADefaultSev, AMsg: string;
  ALine, ACol: Integer): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.RuleId   := ARule;
  Result.FilePath := AFile;
  Result.StartLine:= ALine;
  Result.StartCol := ACol;
  Result.EndLine  := ALine;
  Result.EndCol   := ACol + 1;
  Result.Severity := ACfg.ApplySeverity(ARule, ADefaultSev);
  Result.Message  := AMsg;
end;

function VisibleChain(const AObj: TDfmObj): Boolean;
var
  O: TDfmObj;
begin
  O:= AObj;
  while O <> nil do
  begin
    if IsFalse(O.Val('Visible')) then Exit(False);
    O:= O.Parent;
  end;
  Result:= True;
end;

{ ------------------------------------------------- control / field kinds }

type
  TCtlKind = (ckNone, ckEdit, ckNumeric, ckDate, ckImage, ckCheck, ckMemo, ckCombo);
  TFldKind = (fkOther, fkBool, fkNum, fkDate, fkString, fkMemo, fkBlob, fkGraphic);

function CtlKindOf(const AClass: string): TCtlKind;
begin
  if not HasPart(AClass, ['DB'])
    or HasPart(AClass, ['Navigator', 'Grid', 'Lookup', 'Chart', 'Radio', 'Column', 'StaticText'])
    or EndsText('DBText', AClass) or EndsText('DBLabel', AClass) then Result:= ckNone
  else if HasPart(AClass, ['Image']) then Result:= if HasPart(AClass, ['ImageCombo', 'ImageEdit']) then ckCombo else ckImage { a list with pictures, bound to a number }
  else if HasPart(AClass, ['CheckBox']) then Result:= ckCheck
  else if HasPart(AClass, ['Memo', 'RichEdit']) then Result:= ckMemo
  else if HasPart(AClass, ['ComboBox']) then Result:= ckCombo
  else if HasPart(AClass, ['DateEdit', 'DateTime', 'TimeEdit', 'Calendar']) then Result:= ckDate
  else if HasPart(AClass, ['SpinEdit', 'CurrencyEdit', 'CalcEdit']) then Result:= ckNumeric
  else if HasPart(AClass, ['TextEdit', 'MaskEdit', 'ButtonEdit', 'DBEdit']) then Result:= ckEdit
  else Result:= ckNone;
end;

function FldKindOf(const AClass: string): TFldKind;
begin
  if HasPart(AClass, ['Boolean']) then Result:= fkBool
  else if HasPart(AClass, ['Graphic']) then Result:= fkGraphic
  else if HasPart(AClass, ['Memo']) then Result:= fkMemo
  else if SameText(AClass, 'TBlobField') or HasPart(AClass, ['VarBytes', 'BytesField', 'BinaryField']) then Result:= fkBlob
  else if HasPart(AClass, ['StringField', 'WideStringField', 'AnsiStringField', 'GuidField']) then Result:= fkString
  else if HasPart(AClass, ['DateTime', 'DateField', 'TimeField', 'TimeStamp']) then Result:= fkDate
  else if HasPart(AClass, ['IntegerField', 'SmallintField', 'LargeintField', 'WordField', 'AutoInc', 'FloatField',
    'CurrencyField', 'BCDField', 'FMTBCD', 'SingleField', 'ExtendedField', 'ShortintField', 'ByteField',
    'LongWordField', 'UInt32Field', 'Int64Field']) then Result:= fkNum
  else Result:= fkOther;
end;

function KindMismatch(AField: TFldKind; ACtl: TCtlKind): Boolean;
begin
  case AField of
    fkBlob:            Result:= ACtl not in [ckImage, ckMemo]; { a TBlobField holds text as well }
    fkGraphic:         Result:= ACtl <> ckImage;
    fkBool:            Result:= ACtl in [ckEdit, ckNumeric, ckDate, ckImage, ckMemo];
    fkNum:             Result:= ACtl in [ckImage, ckDate];
    fkDate:            Result:= ACtl in [ckImage, ckNumeric, ckCheck];
    fkString:          Result:= ACtl = ckImage;
    fkMemo:            Result:= ACtl in [ckImage, ckNumeric, ckDate, ckCheck];
  else
    Result:= False;
  end;
end;

function FldKindName(AKind: TFldKind): string;
begin
  case AKind of
    fkBool:    Result:= 'boolean';
    fkNum:     Result:= 'numeric';
    fkDate:    Result:= 'date/time';
    fkString:  Result:= 'string';
    fkMemo:    Result:= 'memo';
    fkBlob:    Result:= 'binary (blob)';
    fkGraphic: Result:= 'graphic';
  else
    Result:= 'other';
  end;
end;

{ The dataset a persistent field belongs to, '' when AObj is no field. Delphi writes the field INSIDE its dataset and stores no
  DataSet property; a field of another module's dataset stands on the form itself and names it (2.8: before, only that form counted). }
function DataSetOfField(const AObj: TDfmObj): string;
begin
  if not AObj.Has('FieldName') or not ContainsText(AObj.ClsName, 'Field') then Exit('');
  Result:= Unq(AObj.Val('DataSet'));
  if (Result = '') and (AObj.Parent <> nil) and (AObj.Parent.Parent <> nil) then Result:= AObj.Parent.ObjName;
end;

{ ------------------------------------------------------------ the rules }

type
  TFindingList = TList<TLintFinding>;

procedure CheckCircular(const AModel: TDfmModel; const ACfg: TLintConfig; const AFile: string; AOut: TFindingList);
const
  EDGE_PROPS: array[0..3] of string = ('DataSet', 'MasterSource', 'DataSource', 'DataSetField');
var
  Color : TDictionary<TDfmObj, Integer>;
  Path  : TList<TDfmObj>;
  Seen  : TDictionary<string, Boolean>;

  procedure Visit(AObj: TDfmObj);
  var
    P    : string;
    Next : TDfmObj;
    St   : Integer;
    K, S : Integer;
    Names: TStringList;
    Key, Msg: string;
    Anchor: TDfmObj;
    O    : TDfmObj;
  begin
    Color.AddOrSetValue(AObj, 1);
    Path.Add(AObj);
    for P in EDGE_PROPS do
    begin
      Next:= AModel.Find(Unq(AObj.Val(P)));
      if Next = nil then Continue;
      if not Color.TryGetValue(Next, St) then St:= 0;
      if St = 0 then Visit(Next)
      else if St = 1 then
      begin
        S:= Path.IndexOf(Next);
        Names:= TStringList.Create;
        try
          Anchor:= Next;
          Msg:= '';
          for K:= S to Path.Count - 1 do
          begin
            O:= Path[K];
            Names.Add(LowerCase(O.ObjName));
            Msg:= Msg + O.ObjName + ' -> ';
            if O.Line < Anchor.Line then Anchor:= O;
          end;
          Msg:= Msg + Next.ObjName;
          Names.Sort;
          Key:= Names.CommaText;
          if not Seen.ContainsKey(Key) then
          begin
            Seen.Add(Key, True);
            AOut.Add(NewFinding(ACfg, RULE_CIRCULAR, AFile, 'warning',
              'Master/detail data source links form a cycle (' + Msg + '); opening the datasets never settles',
              Anchor.Line, 1));
          end;
        finally
          Names.Free;
        end;
      end;
    end;
    Path.Delete(Path.Count - 1);
    Color.AddOrSetValue(AObj, 2);
  end;

var
  O: TDfmObj;
  St: Integer;
begin
  Color:= TDictionary<TDfmObj, Integer>.Create;
  Path:= TList<TDfmObj>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for O in AModel.All do
      if not Color.TryGetValue(O, St) then Visit(O);
  finally
    Seen.Free;
    Path.Free;
    Color.Free;
  end;
end;

/// <summary>Adds to AOut the component named by the target of every `Comp.DataField := ..` /
/// `Comp.DataBinding.DataField := ..` (optionally `Self.`-qualified) assignment under ANode.</summary>
/// <param name="ANode">Subtree to walk; a null node is ignored.</param>
/// <param name="ASrc">The UTF-8 bytes the tree was parsed from.</param>
/// <param name="AOut">Receives lower-case component names.</param>
/// <remarks>The target is read from the assignment node, so comments and strings never match, and a
/// target qualified by another object (`Other.edtB.DataField`) is not this form's edtB.</remarks>
procedure CollectDataFieldTargets(const ANode: TTSNode; const ASrc: TBytes; AOut: TDictionary<string, Boolean>);
var
  I  : Integer;
  Lhs: TTSNode;
  M  : TMatch;
begin
  if ANode.IsNull then Exit;
  if ANode.NodeType = 'assignment' then
  begin
    Lhs:= ANode.ChildByField('lhs');
    if not Lhs.IsNull then
    begin
      M:= TRegEx.Match(TEncoding.UTF8.GetString(ASrc, Integer(Lhs.StartByte), Integer(Lhs.EndByte - Lhs.StartByte)),
        '^\s*(?:Self\s*\.\s*)?([A-Za-z_]\w*)\s*\.\s*(?:DataBinding\s*\.\s*)?DataField\s*$', [roIgnoreCase]);
      if M.Success then AOut.AddOrSetValue(LowerCase(M.Groups[1].Value), True);
    end;
  end;
  for I:= 0 to ANode.NamedChildCount - 1 do CollectDataFieldTargets(ANode.NamedChild(I), ASrc, AOut);
end;

/// <summary>Collects the components whose DataField the owning unit assigns in code.</summary>
/// <param name="ADfmPath">Path of the form file; the paired unit is the same base name with .pas.</param>
/// <returns>Lower-case component names assigned as Comp.DataField:= or Comp.DataBinding.DataField:= (bare or Self.-qualified); empty when there is no paired unit.</returns>
/// <remarks>Reads only the paired unit's own source, through its syntax tree; an assignment in any other unit is deliberately not seen.</remarks>
function CodeBoundFields(const ADfmPath: string): TDictionary<string, Boolean>;
var
  PasPath: string;
  Src    : TBytes;
  Tree   : TTSTree;
begin
  Result:= TDictionary<string, Boolean>.Create;
  PasPath:= ChangeFileExt(ADfmPath, '.pas');
  if not TFile.Exists(PasPath) then Exit;
  Src:= EnsureUtf8Bytes(TSourceFile.ReadAllBytes(PasPath), PasPath);
  Tree:= ParseDelphiUtf8(Src, PasPath);
  try
    if Tree <> nil then CollectDataFieldTargets(Tree.RootNode, Src, Result);
  finally
    Tree.Free;
  end;
end;

{ A copy lands in the container of its original, so only two editors of one container are compared: the same column on two
  pages or in two groups is a choice of the designer (2.12). }
procedure CheckDupBinding(const AModel: TDfmModel; const ACfg: TLintConfig; const AFile: string;
  const ACodeBound: TDictionary<string, Boolean>; AOut: TFindingList);
var
  First    : TDictionary<string, TDfmObj>;
  O, F, Box: TDfmObj;
  Key      : string;
begin
  First:= TDictionary<string, TDfmObj>.Create;
  try
    for O in AModel.All do
    begin
      if CtlKindOf(O.ClsName) = ckNone then Continue;
      if BindSource(O) = '' then Continue;
      if BindField(O) = '' then Continue;
      if ACodeBound.ContainsKey(LowerCase(O.ObjName)) then Continue;
      if IsTrue(O.Val('ReadOnly')) or IsTrue(O.Val('Properties.ReadOnly')) or not VisibleChain(O) then Continue;
      Box:= O.Parent;
      Key:= LowerCase(BindSource(O)) + '|' + LowerCase(BindField(O)) + '|' + (if Box = nil then '' else IntToStr(Box.Line));
      if First.TryGetValue(Key, F) then
        AOut.Add(NewFinding(ACfg, RULE_DUPBIND, AFile, 'warning',
          O.ObjName + ' is bound to ' + BindSource(O) + '.' + BindField(O) + ', which ' + F.ObjName +
          ' (line ' + IntToStr(F.Line) + ') already edits; one of the two is probably a copy-and-paste slip',
          BindFieldLine(O), 1))
      else
        First.Add(Key, O);
    end;
  finally
    First.Free;
  end;
end;

{ True for a property that makes a dataset query-like: its parameters link to the master by name. }
function IsQueryProp(const AName: string): Boolean;
begin
  Result:= StartsText('SQL', AName) or StartsText('SelectSQL', AName) or StartsText('Command', AName)  // dl:ok boolean-expression-complexity@d922 -- REVIEWED 2026-11-14 v151 INT: one flat predicate over fixed values; splitting it does not make it clearer
    or SameText(AName, 'Params') or SameText(AName, 'ProviderName') or StartsText('Proc', AName);
end;

procedure CheckMasterFields(const AModel: TDfmModel; const ACfg: TLintConfig; const AFile: string; AOut: TFindingList);
var
  O: TDfmObj;
  I: Integer;
  QueryLike: Boolean;
  N: string;
begin
  for O in AModel.All do
  begin
    if Unq(O.Val('MasterSource')) = '' then Continue;
    if Unq(O.Val('MasterFields')) <> '' then Continue;
    QueryLike:= False;
    for I:= 0 to O.Props.Count - 1 do
    begin
      N:= O.Props[I].Name;
      if IsQueryProp(N) then QueryLike:= True;
    end;
    if QueryLike then Continue;
    I:= O.IndexOfProp('MasterSource');
    AOut.Add(NewFinding(ACfg, RULE_MASTER, AFile, 'warning',
      O.ObjName + ' has MasterSource ' + Unq(O.Props[I].Value) + ' but no MasterFields: the detail is not filtered and shows every record',
      O.Props[I].Line, O.Props[I].Col));
  end;
end;

{ Field objects of one dataset by lower field name. }
function FieldKey(const ADataSet, AField: string): string;
begin
  Result:= LowerCase(ADataSet) + '|' + LowerCase(AField);
end;

procedure CheckTypeMismatch(const AModel: TDfmModel; const ACfg: TLintConfig; const AFile: string; AOut: TFindingList);
var
  Fields: TDictionary<string, TDfmObj>;
  O, Src, Fld: TDfmObj;
  CK: TCtlKind;
begin
  Fields:= TDictionary<string, TDfmObj>.Create;
  try
    for O in AModel.All do
      if DataSetOfField(O) <> '' then
        Fields.AddOrSetValue(FieldKey(DataSetOfField(O), Unq(O.Val('FieldName'))), O);
    if Fields.Count = 0 then Exit;
    for O in AModel.All do
    begin
      CK:= CtlKindOf(O.ClsName);
      if CK = ckNone then Continue;
      if (BindSource(O) = '') or (BindField(O) = '') then Continue;
      Src:= AModel.Find(BindSource(O));
      if Src = nil then Continue;
      if not Fields.TryGetValue(FieldKey(Unq(Src.Val('DataSet')), BindField(O)), Fld) then Continue;
      if KindMismatch(FldKindOf(Fld.ClsName), CK) then
        AOut.Add(NewFinding(ACfg, RULE_TYPEMISM, AFile, 'warning',
          O.ClsName + ' ' + O.ObjName + ' is bound to ' + Fld.ObjName + ', a ' + FldKindName(FldKindOf(Fld.ClsName)) +
          ' field (' + Fld.ClsName + '); the control does not suit that field type',
          BindFieldLine(O), 1));
    end;
  finally
    Fields.Free;
  end;
end;

{ Field names a grid column collection lists (items with Visible = False dropped). }
procedure CollectColumnFields(const AValue: string; ANames: TStringList);
var
  Lines: TStringList;
  L, T, Cur: string;
  CurHidden: Boolean;

  procedure Flush;
  begin
    if (Cur <> '') and not CurHidden then ANames.Add(LowerCase(Cur));
    Cur:= '';
    CurHidden:= False;
  end;

begin
  Lines:= TStringList.Create;
  try
    Lines.Text:= StringReplace(AValue, #10, sLineBreak, [rfReplaceAll]);
    Cur:= '';
    CurHidden:= False;
    for L in Lines do
    begin
      T:= Trim(L);
      if SameText(T, 'item') or SameText(T, '<item') then Flush
      else if StartsText('FieldName', T) and ContainsStr(T, '=') then Cur:= Unq(Copy(T, Pos('=', T) + 1, MaxInt))
      else if StartsText('Visible', T) and ContainsText(T, 'False') then CurHidden:= True;
    end;
    Flush;
  finally
    Lines.Free;
  end;
end;

type
  TCover = class
  strict private
    FAll  : Boolean;
    FNames: TStringList;
    FUsed : Boolean;
  public
    property All: Boolean read FAll write FAll;
    property Names: TStringList read FNames;
    property Used: Boolean read FUsed write FUsed;
    constructor Create;
    destructor Destroy; override;
  end;

constructor TCover.Create;
begin
  inherited Create;
  FNames:= TStringList.Create;
end;

destructor TCover.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

{ The code of the form's unit gives the field a value: tblAName.Value := .., tblA.FieldByName('Name').AsString := .., tblA['Name'] := ..
  2.9: of this dataset, of a TDataSet handed to an event, or inside a with; not of another query. }
function IsSetInCode(const ASource, ADataSet: string; const AField: TDfmObj): Boolean;
begin
  if ASource = '' then Exit(False);
  if TRegEx.IsMatch(ASource, '\b' + TRegEx.Escape(AField.ObjName) + '\s*\.\s*(Value|Text|As\w+)\s*:=', [roIgnoreCase]) then Exit(True);
  var Name: string:= TRegEx.Escape(Unq(AField.Val('FieldName')));
  for var M: TMatch in TRegEx.Matches(ASource, '(?:\b(\w+)\s*\.\s*)?\bFieldByName\s*\(\s*''' + Name + '''\s*\)\s*\.\s*\w+\s*:=|\b(\w+)\s*\[\s*''([^'']*;)?' + Name + '(;[^'']*)?''\s*\]\s*:=', [roIgnoreCase]) do
  begin
    { Groups holds no group behind the last one that took part: FieldByName inside a with has none }
    var Holder: string:= if M.Groups.Count > 1 then M.Groups[1].Value else '';
    if (Holder = '') and (M.Groups.Count > 2) then Holder:= M.Groups[2].Value;
    if (Holder = '') or SameText(Holder, ADataSet) or TRegEx.IsMatch(ASource, '\b' + Holder + '\s*:\s*TDataSet\b', [roIgnoreCase]) then Exit(True);
  end;
  Result:= False;
end;

{ 2.9: the grid AGrid lets the user type, and the code of the unit adds records to its dataset }
function EntersByGrid(const ASource, ADataSet: string; const AGrid: TDfmObj): Boolean;
begin
  if IsTrue(AGrid.Val('ReadOnly')) or IsFalse(AGrid.Val('OptionsData.Editing')) or IsFalse(AGrid.Val('OptionsData.Inserting')) then Exit(False);
  if AGrid.Has('Options') and (not ContainsText(AGrid.Val('Options'), 'dgEditing') or ContainsText(AGrid.Val('Options'), 'dgRowSelect')) then Exit(False);
  Result:= TRegEx.IsMatch(ASource, '\b' + TRegEx.Escape(ADataSet) + '\s*\.\s*(?:Append|Insert)\s*(?:;|\(\s*\)|\bend\b)', [roIgnoreCase]);
end;

procedure CheckRequired(const AModel: TDfmModel; const ACfg: TLintConfig; const AFile: string; AOut: TFindingList);
var
  Cover: TObjectDictionary<string, TCover>;
  O, Src, DS: TDfmObj;
  C: TCover;
  DsName, K, FldName: string;
  Names: TStringList;
  I: Integer;

  function CoverOf(const ADataSet: string): TCover;
  begin
    if not Cover.TryGetValue(LowerCase(ADataSet), Result) then
    begin
      Result:= TCover.Create;
      Cover.Add(LowerCase(ADataSet), Result);
    end;
  end;

var
  Code: string;
begin
  Code:= '';
  if TFile.Exists(ChangeFileExt(AFile, '.pas')) then Code:= TSourcePage.ByteText(TSourceFile.ReadAllBytes(ChangeFileExt(AFile, '.pas')));
  Cover:= TObjectDictionary<string, TCover>.Create([doOwnsValues]);
  try
    for O in AModel.All do
    begin
      DsName:= if BindSource(O) = '' then Unq(O.Val('DataController.DataSource')) else BindSource(O);
      if DsName = '' then Continue;
      Src:= AModel.Find(DsName);
      if (Src = nil) or (Unq(Src.Val('DataSet')) = '') then Continue;
      C:= CoverOf(Unq(Src.Val('DataSet')));
      { 2.8: records are entered here when an edit control is bound to the dataset; a grid alone shows them, a navigator shows no field }
      var IsGrid: Boolean:= HasPart(O.ClsName, ['Grid', 'TableView', 'CardView']) and not HasPart(O.ClsName, ['CtrlGrid']);
      if (CtlKindOf(O.ClsName) <> ckNone) and (BindField(O) <> '') then C.Used:= True;
      if IsGrid and VisibleChain(O) and EntersByGrid(Code, Unq(Src.Val('DataSet')), O) then C.Used:= True;
      if not VisibleChain(O) then Continue;
      if IsGrid then
      begin
        if O.Has('Columns') then
          CollectColumnFields(O.Val('Columns'), C.Names)
        else
        begin
          { cx-style views keep their columns as child objects, FieldName is the older spelling }
          Names:= TStringList.Create;
          try
            for DS in O.Kids do
              if HasPart(DS.ClsName, ['Column']) and not IsFalse(DS.Val('Visible')) then
                Names.Add(LowerCase(Unq(DS.Val(if DS.Has('FieldName') then 'FieldName' else 'DataBinding.FieldName'))));
            if Names.Count = 0 then C.All:= True else C.Names.AddStrings(Names);
          finally
            Names.Free;
          end;
        end;
      end
      else if BindField(O) <> '' then
        C.Names.Add(LowerCase(BindField(O)));
    end;
    for O in AModel.All do
    begin
      var Owner: string:= DataSetOfField(O);
      if (Owner = '') or not IsTrue(O.Val('Required')) then Continue;
      if IsTrue(O.Val('ReadOnly')) or O.Has('DefaultExpression') or O.Has('AutoGenerateValue')
        or HasPart(O.ClsName, ['AutoInc']) then Continue;
      if O.Has('FieldKind') and not SameText(Trim(O.Val('FieldKind')), 'fkData') then Continue;
      if not Cover.TryGetValue(LowerCase(Owner), C) then Continue;
      if not C.Used or C.All then Continue;
      FldName:= LowerCase(Unq(O.Val('FieldName')));
      K:= FldName;
      I:= C.Names.IndexOf(K);
      if (I >= 0) or IsSetInCode(Code, Owner, O) then Continue;
      AOut.Add(NewFinding(ACfg, RULE_REQUIRED, AFile, 'warning',
        'Field ' + Unq(O.Val('FieldName')) + ' of ' + Owner + ' is Required but no visible data-aware control edits it; '
        + 'neither the user nor the code of this unit gives it a value',
        O.Props[O.IndexOfProp('Required')].Line, 1));
    end;
  finally
    Cover.Free;
  end;
end;

{ ------------------------------------------------------------- policy }

procedure CheckDisallowed(const AModel: TDfmModel; const ACfg: TLintConfig; const AFile: string; AOut: TFindingList);
var
  E: TDisallowedEntry;
  Body, ClsPat, PropPat, ValPat: string;
  P: Integer;
  O: TDfmObj;
  Pr: TDfmProp;
  Msg: string;
begin
  { INBOX-151 #3: "dfm_properties" entries and the 'dfm:' entries of "names", prefix removed }
  for E in ACfg.DfmPolicyEntries do
  begin
    if (Length(E.Exempt) > 0) and TLintConfig.MatchesAnyGlob(AFile, E.Exempt) then Continue;
    Body:= E.Name;
    ValPat:= '';
    P:= Pos('=', Body);
    if P > 0 then
    begin
      ValPat:= Unq(Copy(Body, P + 1, MaxInt));
      Body:= Trim(Copy(Body, 1, P - 1));
    end;
    P:= Pos('.', Body);
    if P = 0 then Continue;
    ClsPat:= Trim(Copy(Body, 1, P - 1));
    PropPat:= Trim(Copy(Body, P + 1, MaxInt));
    if (ClsPat = '') or (PropPat = '') then Continue;
    for O in AModel.All do
    begin
      if (ClsPat <> '*') and not SameText(ClsPat, O.ClsName) then Continue;
      for Pr in O.Props do
      begin
        if not SameText(Pr.Name, PropPat) then Continue;
        if (ValPat <> '') and not SameText(Unq(Pr.Value), ValPat) then Continue;
        Msg:= O.ClsName + '.' + Pr.Name + ' (' + O.ObjName + ') is disallowed in form files by project policy';
        if E.Reason <> '' then Msg:= Msg + ' -- ' + E.Reason;
        AOut.Add(NewFinding(ACfg, RULE_DISALLOW, AFile, 'warning', Msg, Pr.Line, Pr.Col));
      end;
    end;
  end;
end;

{ TDfmBChecker }

class function TDfmBChecker.Run(const ACfg: TLintConfig; const ADfmPath: string;
  const AWants: TFunc<string, Boolean>): TArray<TLintFinding>;
var
  Model: TDfmModel;
  Found : TFindingList;
  CodeBound: TDictionary<string, Boolean>;
begin
  Result:= nil;
  if not TFile.Exists(ADfmPath) then Exit;
  Model:= TDfmModel.Parse(TSourcePage.ByteText(ReadFormBytes(ADfmPath)));
  Found:= TFindingList.Create;
  try
    if AWants(RULE_CIRCULAR) then CheckCircular(Model, ACfg, ADfmPath, Found);
    if AWants(RULE_DUPBIND) then
    begin
      CodeBound:= CodeBoundFields(ADfmPath);
      try
        CheckDupBinding(Model, ACfg, ADfmPath, CodeBound, Found);
      finally
        CodeBound.Free;
      end;
    end;
    if AWants(RULE_MASTER) then CheckMasterFields(Model, ACfg, ADfmPath, Found);
    if AWants(RULE_TYPEMISM) then CheckTypeMismatch(Model, ACfg, ADfmPath, Found);
    if AWants(RULE_REQUIRED) then CheckRequired(Model, ACfg, ADfmPath, Found);
    if AWants(RULE_DISALLOW) then CheckDisallowed(Model, ACfg, ADfmPath, Found);
    if AWants(RULE_CREDENTIAL) then
      for var Leak: TLintFinding in DfmCredentialFindings(ADfmPath) do
      begin
        var Item: TLintFinding:= Leak;
        Item.Severity:= ACfg.ApplySeverity(RULE_CREDENTIAL, Leak.Severity);
        Found.Add(Item);
      end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Model.Free;
  end;
end;

end.
