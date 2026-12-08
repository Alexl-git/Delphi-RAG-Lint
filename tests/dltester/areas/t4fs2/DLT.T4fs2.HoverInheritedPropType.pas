unit DLT.T4fs2.HoverInheritedPropType;

/// <summary>Twin of run_hover_inherited_prop_type.ps1 (1.52 HOVER): a property re-published without a type (`property Text;` in TDerived)
/// shows its ancestor's type and names the declaring ancestor on every surface -- the index-filled signature, CLI hover json / md / plain,
/// a control that declares its own type (no declared_in), field / var / const / param / local var types, generic types parsed whole, and
/// the LSP textDocument/hover + draglint/hoverBundle model on a use site, the re-publication, a local var and TBase.Text.</summary>
/// <remarks>One test per Check line of the runner (39). Every engine call is spawned; the fixture and the scripted lsp stdin live in a
/// TC4Fx scratch folder. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_inherited_prop_type.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverInheritedPropTypeTest = class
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
    procedure T1HoverInheritedPropTypeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  BASE_TEXT = '''
    unit uPropBase;

    interface

    const
      CMax: Integer = 5;

    var
      GVal: Double;

    type
      TBase = class(TObject)
      private
        FText: string;
        FMap: TDictionary<string, Integer>;
      protected
        property Text: string read FText write FText;
        property Map: TDictionary<string, Integer> read FMap;
      end;

      TMid = class(TBase)
      end;

      TDerived = class(TMid)
      public
        FCount: Integer;
        procedure Run(const AName: string);
      published
        property Text;
        property Map;
      end;

    implementation

    procedure TDerived.Run(const AName: string);
    var
      L: Integer;
    begin
      L:= Length(AName);
      Text:= AName;
    end;

    end.
    ''';
  USE_TEXT = '''
    unit uPropUse;

    interface

    uses uPropBase;

    procedure Touch(E: TDerived);

    implementation

    procedure Touch(E: TDerived);
    begin
      E.Text:= 'x';
    end;

    end.
    ''';
  TYPE_PAIRS: array[0..4, 0..1] of string = (('uPropBase.TDerived.FCount', 'Integer'), ('uPropBase.GVal', 'Double'),
    ('uPropBase.CMax', 'Integer'), ('uPropBase.TDerived.Run.AName', 'string'), ('uPropBase.TDerived.Run.L', 'Integer'));
  DERIVED_TEXT = 'uPropBase.TDerived.Text';
  BASE_QN = 'uPropBase.TBase';
  MAP_TYPE = 'TDictionary<string, Integer>';
  ID_HOVER = 2;
  ID_BUNDLE = 3;
  ID_SHUTDOWN = 4;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';

type
  /// <summary>One lsp reply of the runner's Invoke-Lsp.</summary>
  TLspAnswer = record
    Md: string;
    HasModel: Boolean;
    ModelType: string;
    ModelDeclaredIn: string;
  end;

  /// <summary>The script state shared by the helper methods.</summary>
  TRun = class
  strict private
    FFx: TC4Fx;
    FDb: string;
  public
    constructor Create(pFx: TC4Fx; const pDb: string);
    function HoverJson(const pQn: string): TJSONObject;
    function Str(pJ: TJSONObject; const pKey: string): string;
    function Lsp(const pFile: string; pLine, pChar: Integer): TLspAnswer;
  end;

constructor TRun.Create(pFx: TC4Fx; const pDb: string);
begin
  inherited Create;
  FFx:= pFx;
  FDb:= TT4fDb.Guard(pDb);
end;

function TRun.HoverJson(const pQn: string): TJSONObject;
begin
  Result:= TS2.Obj(TS2.Hover(FFx, FDb, pQn, 'json'));
end;

function TRun.Str(pJ: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if pJ <> nil then
    Result:= pJ.GetValue<string>(pKey, '');
end;

function TRun.Lsp(const pFile: string; pLine, pChar: Integer): TLspAnswer;
begin
  Result:= Default(TLspAnswer);
  Result.Md:= '<NO REPLY>';
  var Uri: string:= 'file:///' + pFile.Replace('\', '/');
  var Pos: string:= TT4fRpc.PosParams(Uri, pLine, pChar);
  var Open: string:= '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
    TT4fRpc.JStr(FFx.Text(pFile.Substring(FFx.Work.Length + 1))) + '}}';
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', Open)) + TT4fRpc.Frame(TT4fRpc.Msg(ID_HOVER, 'textDocument/hover', Pos)) +
    TT4fRpc.Frame(TT4fRpc.Msg(ID_BUNDLE, 'draglint/hoverBundle', Pos)) + TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}'));
  var R: TT4fRpcResult:= TT4fRpc.Script(TS2.Exe, ['lsp', '--db', FDb], Stdin, FFx.Work, True);
  try
    var H: TJSONValue:= R.ResultOf(ID_HOVER);
    if H is TJSONObject then
      Result.Md:= TJSONObject(H).GetValue<string>('contents.value', '')
    else if R.Response(ID_HOVER) <> nil then
      Result.Md:= '';
    var B: TJSONValue:= R.ResultOf(ID_BUNDLE);
    if B is TJSONObject then
    begin
      var M: TJSONValue:= TJSONObject(B).GetValue('model');
      if M is TJSONObject then
      begin
        Result.HasModel:= True;
        Result.ModelType:= TJSONObject(M).GetValue<string>('type', '');
        Result.ModelDeclaredIn:= TJSONObject(M).GetValue<string>('declared_in', '');
      end;
    end;
  finally
    R.Free;
  end;
end;

/// <summary>Pos0: the first line containing pNeedle (the runner's -like '*needle*') and the index of pWord in it.</summary>
procedure Pos0(const pText, pNeedle, pWord: string; out pLine, pChar: Integer);
begin
  pLine:= 0;
  pChar:= 0;
  var Lines: TArray<string>:= pText.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].ToLower.Contains(pNeedle.ToLower) then
    begin
      pLine:= I;
      pChar:= Lines[I].IndexOf(pWord);
      Exit;
    end;
end;

procedure TDLT4fs2HoverInheritedPropTypeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2hipt');
  try
    Fx.Put('src\uPropBase.pas', BASE_TEXT);
    Fx.Put('src\uPropUse.pas', USE_TEXT);
    var Db: string:= Fx.P('hov.sqlite');
    var Code: Integer:= TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('index exits 0', Code = 0, 'exit=' + IntToStr(Code));
    var Run: TRun:= TRun.Create(Fx, Db);
    try
      // (1) premise
      FRec.Add('TDerived.Text signature is the filled : string', TS2.SigOf(Fx, Db, DERIVED_TEXT) = ': string', 'got: [' + TS2.SigOf(Fx, Db, DERIVED_TEXT) + ']');
      FRec.Add('TBase.Text signature is string in the index', TS2.SigOf(Fx, Db, BASE_QN + '.Text') = 'string', 'got: [' + TS2.SigOf(Fx, Db, BASE_QN + '.Text') + ']');
      // (2) CLI hover on the re-published property
      var J: TJSONObject:= Run.HoverJson(DERIVED_TEXT);
      try
        FRec.Add('json parses', J <> nil);
        FRec.Add('json type = string', SameText(Run.Str(J, 'type'), 'string'), 'got: [' + Run.Str(J, 'type') + ']');
        FRec.Add('json declared_in = uPropBase.TBase', SameText(Run.Str(J, 'declared_in'), BASE_QN), 'got: [' + Run.Str(J, 'declared_in') + ']');
        FRec.Add('json signature = string (the plugin renders signature)', SameText(Run.Str(J, 'signature'), 'string'),
          'got: [' + Run.Str(J, 'signature') + ']');
      finally
        J.Free;
      end;
      var Md: string:= TS2.Hover(Fx, Db, DERIVED_TEXT, 'md').Replace(#13#10, #10);
      FRec.Add('md shows Text: string', TS2.Rx(Md, 'Text: string'), 'got: [' + Md + ']');
      FRec.Add('md names the declaring ancestor', TS2.Rx(Md, 'declared in `?uPropBase\.TBase'), 'got: [' + Md + ']');
      var Pl: string:= TS2.Txt(Fx, ['hover', '--qname', DERIVED_TEXT, '--db', Db]).Replace(#13#10, #10);
      FRec.Add('plain shows Text: string + the ancestor', TS2.Rx(Pl, 'Text: string') and TS2.Rx(Pl, 'declared in uPropBase\.TBase'), 'got: [' + Pl + ']');
      // (3) control
      var JB: TJSONObject:= Run.HoverJson(BASE_QN + '.Text');
      try
        FRec.Add('TBase.Text json type = string', SameText(Run.Str(JB, 'type'), 'string'), 'got: [' + Run.Str(JB, 'type') + ']');
        FRec.Add('TBase.Text has NO declared_in', Run.Str(JB, 'declared_in') = '', 'got: [' + Run.Str(JB, 'declared_in') + ']');
      finally
        JB.Free;
      end;
      // (4) other kinds
      for var I: Integer:= 0 to High(TYPE_PAIRS) do
      begin
        var K: TJSONObject:= Run.HoverJson(TYPE_PAIRS[I, 0]);
        try
          FRec.Add(TYPE_PAIRS[I, 0] + ' json type = ' + TYPE_PAIRS[I, 1], SameText(Run.Str(K, 'type'), TYPE_PAIRS[I, 1]), 'got: [' + Run.Str(K, 'type') + ']');
        finally
          K.Free;
        end;
      end;
      var JM: TJSONObject:= Run.HoverJson('uPropBase.TDerived.Run');
      try
        FRec.Add('NEGATIVE: a method has no type field value', Run.Str(JM, 'type') = '', 'got: [' + Run.Str(JM, 'type') + ']');
      finally
        JM.Free;
      end;
      // (5)/(6) the filled row
      FRec.Add('hover --write-back is gone (rejected)', TS2.Go(Fx, ['hover', '--qname', DERIVED_TEXT, '--db', Db, '--write-back']).ExitCode <> 0);
      var J2: TJSONObject:= Run.HoverJson(DERIVED_TEXT);
      try
        FRec.Add('second hover: type = string', SameText(Run.Str(J2, 'type'), 'string'), 'got: [' + Run.Str(J2, 'type') + ']');
        FRec.Add('second hover: still declared in uPropBase.TBase', SameText(Run.Str(J2, 'declared_in'), BASE_QN), 'got: [' + Run.Str(J2, 'declared_in') + ']');
        FRec.Add('second hover: signature normalised (no leading colon)', SameText(Run.Str(J2, 'signature'), 'string'), 'got: [' + Run.Str(J2, 'signature') + ']');
      finally
        J2.Free;
      end;
      var Md2: string:= TS2.Hover(Fx, Db, DERIVED_TEXT, 'md').Replace(#13#10, #10);
      FRec.Add('second hover md: no doubled colon', TS2.Rx(Md2, 'Text: string') and not TS2.Rx(Md2, ':\s*:'), 'got: [' + Md2 + ']');
      // (7) LSP hover + hoverBundle
      TS2.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--rebuild']);
      FRec.Add('--rebuild re-fills the row', TS2.SigOf(Fx, Db, DERIVED_TEXT) = ': string', 'got: [' + TS2.SigOf(Fx, Db, DERIVED_TEXT) + ']');
      var BaseFile: string:= Fx.P('src\uPropBase.pas');
      var UseFile: string:= Fx.P('src\uPropUse.pas');
      var L, C: Integer;
      Pos0(USE_TEXT, 'E.Text:=', 'Text', L, C);
      var A: TLspAnswer:= Run.Lsp(UseFile, L, C);
      FRec.Add('LSP use-site hover chose the re-publication (premise)', TS2.Rx(A.Md, 'uPropBase\.TDerived\.Text'), 'got: [' + A.Md + ']');
      FRec.Add('LSP hover on the re-publication shows property Text: string', TS2.Rx(A.Md, 'property Text: string'), 'got: [' + A.Md + ']');
      FRec.Add('LSP hover names the declaring ancestor', TS2.Rx(A.Md, 'declared in `?uPropBase\.TBase'), 'got: [' + A.Md + ']');
      FRec.Add('hoverBundle model type = string', A.HasModel and SameText(A.ModelType, 'string'), 'got: [' + A.ModelType + ']');
      FRec.Add('hoverBundle model declared_in = uPropBase.TBase', A.HasModel and SameText(A.ModelDeclaredIn, BASE_QN), 'got: [' + A.ModelDeclaredIn + ']');
      Pos0(BASE_TEXT, 'Text:= AName;', 'Text', L, C);
      A:= Run.Lsp(BaseFile, L, C);
      FRec.Add('LSP hover at a same-class use site shows Text: string', TS2.Rx(A.Md, 'Text: string'), 'got: [' + A.Md + ']');
      Pos0(BASE_TEXT, 'L:= Length(AName);', 'L:=', L, C);
      A:= Run.Lsp(BaseFile, L, C);
      FRec.Add('LSP hover on a local var shows L: Integer', TS2.Rx(A.Md, 'L: Integer'), 'got: [' + A.Md + ']');
      Pos0(BASE_TEXT, 'property Text: string read', 'Text', L, C);
      A:= Run.Lsp(BaseFile, L, C);
      FRec.Add('CONTROL: LSP hover on TBase.Text shows its own type', TS2.Rx(A.Md, 'property Text: string'), 'got: [' + A.Md + ']');
      FRec.Add('CONTROL: TBase.Text names no ancestor', not TS2.Rx(A.Md, 'declared in'), 'got: [' + A.Md + ']');
      FRec.Add('LSP left the stored type alone', TS2.SigOf(Fx, Db, DERIVED_TEXT) = ': string', 'got: [' + TS2.SigOf(Fx, Db, DERIVED_TEXT) + ']');
      // (8) generic types are parsed whole
      var JG: TJSONObject:= Run.HoverJson(BASE_QN + '.Map');
      try
        FRec.Add('own-accessor generic: type = TDictionary<string, Integer>', SameText(Run.Str(JG, 'type'), MAP_TYPE), 'got: [' + Run.Str(JG, 'type') + ']');
        FRec.Add('own-accessor generic: signature keeps the full type', SameText(Run.Str(JG, 'signature'), MAP_TYPE), 'got: [' + Run.Str(JG, 'signature') + ']');
      finally
        JG.Free;
      end;
      var JR: TJSONObject:= Run.HoverJson('uPropBase.TDerived.Map');
      try
        FRec.Add('re-published generic: type = TDictionary<string, Integer>', SameText(Run.Str(JR, 'type'), MAP_TYPE), 'got: [' + Run.Str(JR, 'type') + ']');
        FRec.Add('re-published generic: signature = the full type', SameText(Run.Str(JR, 'signature'), MAP_TYPE), 'got: [' + Run.Str(JR, 'signature') + ']');
        FRec.Add('re-published generic: declared in uPropBase.TBase', SameText(Run.Str(JR, 'declared_in'), BASE_QN), 'got: [' + Run.Str(JR, 'declared_in') + ']');
      finally
        JR.Free;
      end;
    finally
      Run.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverInheritedPropTypeTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverInheritedPropTypeTest.T1HoverInheritedPropTypeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure Register4fs2Hipt;
begin
  var Ids: TArray<string>:= ['index exits 0', 'TDerived.Text signature is the filled : string', 'TBase.Text signature is string in the index',
    'json parses', 'json type = string', 'json declared_in = uPropBase.TBase', 'json signature = string (the plugin renders signature)',
    'md shows Text: string', 'md names the declaring ancestor', 'plain shows Text: string + the ancestor', 'TBase.Text json type = string',
    'TBase.Text has NO declared_in'];
  for var I: Integer:= 0 to High(TYPE_PAIRS) do
    Ids:= Ids + [TYPE_PAIRS[I, 0] + ' json type = ' + TYPE_PAIRS[I, 1]];
  Ids:= Ids + ['NEGATIVE: a method has no type field value', 'hover --write-back is gone (rejected)', 'second hover: type = string',
    'second hover: still declared in uPropBase.TBase', 'second hover: signature normalised (no leading colon)',
    'second hover md: no doubled colon', '--rebuild re-fills the row', 'LSP use-site hover chose the re-publication (premise)',
    'LSP hover on the re-publication shows property Text: string', 'LSP hover names the declaring ancestor', 'hoverBundle model type = string',
    'hoverBundle model declared_in = uPropBase.TBase', 'LSP hover at a same-class use site shows Text: string',
    'LSP hover on a local var shows L: Integer', 'CONTROL: LSP hover on TBase.Text shows its own type', 'CONTROL: TBase.Text names no ancestor',
    'LSP left the stored type alone', 'own-accessor generic: type = TDictionary<string, Integer>', 'own-accessor generic: signature keeps the full type',
    're-published generic: type = TDictionary<string, Integer>', 're-published generic: signature = the full type',
    're-published generic: declared in uPropBase.TBase'];
  TC4Registry.Add('T1HoverInheritedPropTypeCheck', Ids);
end;

initialization
  Register4fs2Hipt;
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverInheritedPropTypeTest);

end.
