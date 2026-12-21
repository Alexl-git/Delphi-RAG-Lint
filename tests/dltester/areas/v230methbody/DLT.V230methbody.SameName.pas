unit DLT.V230methbody.SameName;

/// <summary>Lane METHBODY23 (2.3, extraction): a FREE routine body (`procedure Unhook;`) binds to the free
/// declaration and a qualified body (`procedure THooks.Unhook;`) to the method, whichever is declared or written
/// first. Before the fix the free body's undotted name matched the method by qualified-name suffix, so the method
/// took the free body's range and its own body had no enclosing routine (EurekaLog EHook).</summary>
/// <remarks>Fixture tests\dltester\areas\v230methbody\fixtures\mb is copied to a scratch folder and indexed into a
/// scratch DB. Every fixture line tagged `ENC:Q` must hold a call whose enclosing symbol has qualified name Q, and
/// every routine named Unhook / Hook must carry a body range of its own. uMb1 = the EHook shape (RED before the fix);
/// uMb2 = method body first; uMb3 = class declared before the free routine, and an implementation-only free routine
/// (positive controls). Category v230methbody.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A free routine body and a same-name method body bind to their own declarations.</summary>
  [TestFixture]
  [Category('v230methbody')]
  TDLTV230MethbodySameNameTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230MethbodyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  CTaggedLines = 8; // ENC: tags over uMb1..uMb3
  CRoutines = 8; // routine symbols named Unhook / Hook over uMb1..uMb3
  CCallSql = 'SELECT f.path, r.start_line, COALESCE(s.qualified_name, ''<null>'') FROM refs r ' +
    'JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id ' +
    'WHERE r.kind = ''call'' AND r.name_text = ''Y'' ORDER BY f.path, r.start_line';
  CRangeSql = 'SELECT qualified_name, COALESCE(impl_start_line, 0) FROM symbols ' +
    'WHERE name IN (''Unhook'', ''Hook'') AND kind IN (''procedure'', ''function'', ''method'') ORDER BY qualified_name';

{ "line:Q" for every line of pText tagged ENC:Q. }
function TaggedKeys(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Re: TRegEx:= TRegEx.Create('// ENC:([\w.]+)');
  var Lines: TArray<string>:= pText.Split([sLineBreak]);
  for var i:= 0 to High(Lines) do
  begin
    var M: TMatch:= Re.Match(Lines[i]);
    if M.Success then Result:= Result + [IntToStr(i + 1) + ':' + M.Groups[1].Value];
  end;
end;

procedure TDLTV230MethbodySameNameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230methbody');
  try
    var Src: string:= Fx.P('mb');
    Fx.CopyFixture('tests\dltester\areas\v230methbody\fixtures\mb', 'mb');
    var Db: string:= Fx.P('mb.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('x0 fixture indexed', TFile.Exists(Db), '');
    var Want: TArray<string>:= nil;
    for var U in ['uMb1', 'uMb2', 'uMb3'] do
      Want:= Want + TaggedKeys(TFile.ReadAllText(TPath.Combine(Src, U + '.pas')));
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, CCallSql);
    var Have: TArray<string>:= nil;
    for var Row in Rows.Rows do Have:= Have + [Row[1] + ':' + Row[2]];
    var D: string:= '(got: ' + TTwinKit.Join(Have) + '; want: ' + TTwinKit.Join(Want) + ')';
    var CheckTag: TFunc<string, Boolean>:=
      function(pQName: string): Boolean
      begin
        Result:= False;
        for var W in Want do
          if W.EndsWith(':' + pQName) then Exit(TTwinKit.Has(Have, W));
      end;
    FRec.Add('x1 positive control: method body first, the method body is enclosed by uMb2.THooks.Unhook',
      CheckTag('uMb2.THooks.Unhook'), D);
    FRec.Add('x2 positive control: class declared first, both bodies enclosed (uMb3)',
      CheckTag('uMb3.Unhook') and CheckTag('uMb3.THooks.Unhook'), D);
    FRec.Add('x3 positive control: implementation-only free Hook and method Hook enclosed (uMb3)',
      CheckTag('uMb3.Hook') and CheckTag('uMb3.THooks.Hook'), D);
    FRec.Add('x4 EHook repro: the free body is enclosed by the free routine uMb1.Unhook', CheckTag('uMb1.Unhook'), D);
    FRec.Add('x5 EHook repro: the method body is enclosed by uMb1.THooks.Unhook', CheckTag('uMb1.THooks.Unhook'), D);
    FRec.Add('x6 method body first: the free body is enclosed by uMb2.Unhook', CheckTag('uMb2.Unhook'), D);
    FRec.Add('x7 every tagged line holds exactly its row (8 = 8)', (Length(Want) = CTaggedLines) and
      (Length(TTwinKit.Minus(Want, Have)) = 0) and (Length(TTwinKit.Minus(Have, Want)) = 0), D);
    var Ranges: TTwinRows:= TT3.Sql(Fx, Db, CRangeSql);
    var Starts: TArray<string>:= nil;
    var Missing: TArray<string>:= nil;
    var All: TArray<string>:= nil;
    for var Row in Ranges.Rows do
    begin
      All:= All + [Row[0] + '@' + Row[1]];
      if Row[1] = '0' then Missing:= Missing + [Row[0]]
      else if not TTwinKit.Has(Starts, Row[0].Split(['.'])[0] + ':' + Row[1]) then
        Starts:= Starts + [Row[0].Split(['.'])[0] + ':' + Row[1]];
    end;
    FRec.Add('x8 every Unhook / Hook routine has its own body range (8 routines, 8 distinct starts)',
      (Length(All) = CRoutines) and (Length(Missing) = 0) and (Length(Starts) = CRoutines),
      '(rows: ' + TTwinKit.Join(All) + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230MethbodySameNameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230MethbodySameNameTest.V230MethbodyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230MethbodyCheck', ['x0 fixture indexed',
    'x1 positive control: method body first, the method body is enclosed by uMb2.THooks.Unhook',
    'x2 positive control: class declared first, both bodies enclosed (uMb3)',
    'x3 positive control: implementation-only free Hook and method Hook enclosed (uMb3)',
    'x4 EHook repro: the free body is enclosed by the free routine uMb1.Unhook',
    'x5 EHook repro: the method body is enclosed by uMb1.THooks.Unhook',
    'x6 method body first: the free body is enclosed by uMb2.Unhook',
    'x7 every tagged line holds exactly its row (8 = 8)',
    'x8 every Unhook / Hook routine has its own body range (8 routines, 8 distinct starts)']);
  TDUnitX.RegisterTestFixture(TDLTV230MethbodySameNameTest);

end.
