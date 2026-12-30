unit DLT.V315index.Defines;

/// <summary>2.15 INDEX315: the conditional defines of an index without a project file: --define, and "defines" of a manifest section.</summary>
/// <remarks>Category v315index. The source has a routine per branch; the routines in the index say which branches were read.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Runs over one source with different defines.</summary>
  [TestFixture]
  [Category('v315index')]
  TDLTV315indexDefinesTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckTyped(AFx: TC4Fx);
    procedure CheckRefused(AFx: TC4Fx);
    procedure CheckManifest(AFx: TC4Fx);
  public
    /// <summary>Makes the runs and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V315indexDefinesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  SHOWN_OUT = 3000;
  REFUSED   = 2;    { exit code of a usage error }
  CT_CHECKS: TArray<string> = [
    'without-defines', 'define-reads-the-branch', 'define-with-number', 'one-file-keeps-the-define', 'next-run-keeps-the-define', 'next-run-reads-nothing',
    'other-define-reads-again', 'rebuild-drops-the-define', 'bad-define-is-refused', 'bad-number-is-refused', 'project-refuses-define', 'all-refuses-define',
    'section-has-its-defines', 'section-run-again-reads-nothing', 'section-of-the-db-is-used-by-hand', 'section-with-other-defines-reads-again',
    'project-section-warns'];

{ The routines of an index, sorted: the source has WithLib or NoLib, and High when LEVEL is 3 or more. }
function Routines(AFx: TC4Fx; const ADb: string): string;
begin
  Result:= '';
  var Said: string:= AFx.Run(['sql', '--db', AFx.P(ADb), '--query', 'SELECT ''['' || name || '']'' AS r FROM symbols WHERE kind = ''procedure''']).Out;
  for var Name: string in TArray<string>.Create('High', 'NoLib', 'WithLib') do
    if Said.Contains('[' + Name + ']') then Result:= Result + Name + ' ';
  Result:= Result.Trim;
end;

procedure TDLTV315indexDefinesTest.CheckTyped(AFx: TC4Fx);

  procedure Step(const AId, AWanted: string; const AMore: TArray<string>; const AIn: string = 'src');
  begin
    var Args: TArray<string>:= ['index', AFx.P(AIn), '--db', AFx.P('d.sqlite'), '--library-db', 'none'];
    Args:= Args + AMore;
    var Said: string:= AFx.Run(Args).Out;
    var Got: string:= Routines(AFx, 'd.sqlite');
    FRec.Add(AId, Got = AWanted, 'wanted ' + AWanted + ', got ' + Got + #10 + Copy(Said, 1, SHOWN_OUT));
    if AId = 'next-run-keeps-the-define' then FRec.Add('next-run-reads-nothing', Said.Contains('skipped 1 up-to-date') and not Said.Contains('U.pas ->'), Copy(Said, 1, SHOWN_OUT));
  end;

begin
  Step('without-defines', 'NoLib', []);
  Step('define-reads-the-branch', 'WithLib', ['--define', 'MyLib']);
  Step('define-with-number', 'High WithLib', ['--define', 'MYLIB', '--define', 'LEVEL=3']);
  AFx.Put('src\U.pas', AFx.Text('src\U.pas') + #10);
  Step('one-file-keeps-the-define', 'High WithLib', [], 'src\U.pas');
  Step('next-run-keeps-the-define', 'High WithLib', []);
  Step('other-define-reads-again', 'High NoLib', ['--define', 'LEVEL=4']);
  Step('rebuild-drops-the-define', 'NoLib', ['--rebuild']);
end;

procedure TDLTV315indexDefinesTest.CheckRefused(AFx: TC4Fx);

  procedure Step(const AId, AWanted: string; const AArgs: TArray<string>);
  begin
    var Res: TC4Res:= AFx.Run(AArgs);
    FRec.Add(AId, (Res.Code = REFUSED) and Res.Out.Contains(AWanted), Format('exit %d: %s', [Res.Code, Copy(Res.Out, 1, SHOWN_OUT)]));
  end;

begin
  AFx.Put('app\App.dpr', 'program App;'#10'begin'#10'end.'#10);
  Step('bad-define-is-refused', '"two words"', ['index', AFx.P('src'), '--db', AFx.P('r.sqlite'), '--define', 'two words']);
  Step('bad-number-is-refused', '"LEVEL=high"', ['index', AFx.P('src'), '--db', AFx.P('r.sqlite'), '--define', 'LEVEL=high']);
  Step('project-refuses-define', 'project file', ['index', '--project', AFx.P('app\App.dpr'), '--db', AFx.P('r.sqlite'), '--define', 'MYLIB']);
  Step('all-refuses-define', '"defines" in the manifest', ['index', '--all', '--define', 'MYLIB']);
end;

procedure TDLTV315indexDefinesTest.CheckManifest(AFx: TC4Fx);

  procedure Manifest(const ADefines: string);
  begin
    var Src: string:= AFx.P('src').Replace('\', '/');
    AFx.Put('.drag-lint.json', '{ "indexes": { "outDir": "' + AFx.P('out').Replace('\', '/') + '", "sections": [' +
      '{ "name": "Lib", "db": "lib.sqlite", "include": ["' + Src + '"], "defines": ' + ADefines + ' },' +
      '{ "name": "App", "db": "app.sqlite", "include": ["' + AFx.P('app\App.dpr').Replace('\', '/') + '"], "defines": ["MYLIB"] } ] } }');
  end;

  function RunAll: string;
  begin
    Result:= AFx.Run(['index', '--all', '--config', AFx.P('.drag-lint.json')]).Out;
  end;

  procedure Note(const AId, AWanted, ASaid: string; AAlso: Boolean = True);
  begin
    var Got: string:= Routines(AFx, 'out\lib.sqlite');
    FRec.Add(AId, AAlso and (Got = AWanted), 'wanted ' + AWanted + ', got ' + Got + #10 + Copy(ASaid, 1, SHOWN_OUT));
  end;

begin
  AFx.Cwd:= AFx.Work;
  Manifest('["MYLIB", "LEVEL=3"]');
  var Said: string:= RunAll;
  Note('section-has-its-defines', 'High WithLib', Said);
  FRec.Add('project-section-warns', Said.Contains('section App: "defines" is for library and folder sections'), Copy(Said, 1, SHOWN_OUT));
  Said:= RunAll;
  Note('section-run-again-reads-nothing', 'High WithLib', Said, not Said.Contains('U.pas ->'));
  Said:= AFx.Run(['index', AFx.P('src'), '--db', AFx.P('out\lib.sqlite'), '--library-db', 'none']).Out;
  Note('section-of-the-db-is-used-by-hand', 'High WithLib', Said, Said.Contains('from the manifest section'));
  Manifest('"LEVEL=3"');
  Said:= RunAll;
  Note('section-with-other-defines-reads-again', 'High NoLib', Said);
end;

procedure TDLTV315indexDefinesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v315indexdef');
  try
    Fx.Put('src\U.pas', string.Join(#10, ['unit U;', 'interface', '{$IFDEF MYLIB}', 'procedure WithLib;', '{$ELSE}', 'procedure NoLib;', '{$ENDIF}',
      '{$IF Defined(LEVEL)}', '{$IF LEVEL >= 3}', 'procedure High;', '{$IFEND}', '{$IFEND}', 'implementation', '{$IFDEF MYLIB}', 'procedure WithLib; begin end;', '{$ELSE}',
      'procedure NoLib; begin end;', '{$ENDIF}', '{$IF Defined(LEVEL)}', 'procedure High; begin end;', '{$IFEND}', 'end.', '']));
    CheckTyped(Fx);
    CheckRefused(Fx);
    CheckManifest(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV315indexDefinesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV315indexDefinesTest.V315indexDefinesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V315indexDefinesCheck', CT_CHECKS);
  TDUnitX.RegisterTestFixture(TDLTV315indexDefinesTest);

end.
