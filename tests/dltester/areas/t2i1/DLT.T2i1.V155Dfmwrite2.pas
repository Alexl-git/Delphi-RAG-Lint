unit DLT.T2i1.V155Dfmwrite2;

/// <summary>`repo write-dfm`, the 1.55 owner rulings (spec docs\superpowers\specs\2026-11-26-dfmwrite2-design.md): a field event the repository holds and the form lacks is created (DFM + declaration + method, unchecked, written only by --select, a new field brings its event, a name the unit has or two fields share is BLOCKED, the method goes before a closing begin..end. block); removing a field takes its grid / layout items with it; the BDE policy per project (setting fieldrepo.bde: full / readonly / none, unknown or non-string values refused, the project of the repository decides for a form outside every project, one policy per form, BDE descendants known from the project index or by name).</summary>
/// <remarks>Twin of tests\autotest\run_v155_DFMWRITE2.ps1 (62 checks, one test per check, same ids as the runner prints; the runner's two checks named from a variable carry the expanded name). The runs happen once, in the fixture set-up, on scratch copies of tests\fixtures\fieldrepo\dfmwrite. The four forms the runner compiles and loads (E3f, E4d, E9b) go through the dcc gate (DLT.T4e.Dcc, build\_build_fieldrepo_dfmwrite_form_local.bat, DevExpress); the runner's -SkipForm is not set. File texts are read raw (Latin1, CRLF kept) like the runner; engine output is normalised to LF lines. Category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v155_DFMWRITE2.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1V155Dfmwrite2Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSrc: string;
    FY: string;
    FBk: string;
    FSel: string;
    function Eng(const pArgs: array of string): TC4Res;
    function Wd(const pMore: array of string; const pDfm, pRepo: string): TC4Res;
    function NewForms(const pName: string): string;
    function BuildForm(const pDir: string): string;
    function NewBdeForms(const pName, pPolicy: string; const pClass: string = 'TTable'): string;
    function NewIndexed(const pName, pClass: string; pIndex: Boolean): string;
    procedure Ck(const pId: string; pOk: Boolean; const pDetail: string = '');
    procedure PutSel(const pR: TC4Res; const pIds: array of string);
    procedure PartEvents;
    procedure PartRemove;
    procedure PartBde;
    procedure PartBdeBlocked;
    procedure PartBdeProject;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure I1V155Dfmwrite2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common,
  DLT.T2i1.Common;

const
  LF = #10;
  CRLF = #13#10;
  BdeNames: array[0..3] of string = ('--dataset', 'memOrders', '--names', 'ID,QTY,OLDCOL,USEDCOL,PRICE');
  BdeDelNames: array[0..3] of string = ('--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,USEDCOL');
  InsPrice = 'insert uAllKinds\.dfm memOrdersPRICE:  -> TBCDField[^\n]*\n';
  InsPriceFd = 'insert uAllKinds\.dfm memOrdersPRICE:  -> TCurrencyField[^\n]*\n'; // the class in a FireDAC dataset (2.14)
  EvQty = 'insert uAllKinds\.dfm memOrdersQTY OnGetText:  -> memOrdersQTYGetText\n';
  DelCol = 'delete uAllKinds\.dfm TreeNOTE: TcxDBTreeListColumn; DataBinding\.FieldName = ''NOTE'' -> \n';
  DelOld = 'delete uAllKinds\.dfm memOrdersOLDCOL: [^\n]*\n';
  NamesAll: array[0..3] of string = ('--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,OLDCOL,USEDCOL,PRICE');
  EvPrice = 'insert uAllKinds\.dfm memOrdersPRICE OnGetText:  -> memOrdersPRICEGetText';
  NotBde = 'BLOCKED: BDE';
  ReadOnlyMsg = 'BDE dataset: read only \(project policy\)';
  NoneMsg = 'BDE not allowed in this project';
  B5Pols: array[0..2] of string = ('full', 'readonly', 'none');
  BadValues: array[0..4] of string = ('true', '0', '["none"]', '{"x": 1}', 'null');
  OneHandlerTwoFields = 'handler memOrdersPRICEGetText is the name of two fields';
  UnitMyData = 'unit uMyData;'#10#10'interface'#10#10'uses'#10'  DBTables, FireDAC.Comp.Client;'#10#10'type'#10'  TMyQuery = class(TQuery)'#10'  end;'#10#10 +
    '  TMyQuery2 = class(TMyQuery)'#10'  end;'#10#10'  TMyMem = class(TFDMemTable)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  E12aTail = 'begin'#10'  RegisterClass(TfrmAllKinds);'#10'end.';
  TailChars = 900;
  E12bTail = 'procedure Tail;'#10'begin'#10'  if True then'#10'  begin'#10'    case 1 of'#10'      1: ;'#10'    end;'#10'  end;'#10'end;'#10#10 +
    'begin'#10'  try'#10'    RegisterClass(TfrmAllKinds);'#10'  finally'#10'  end;'#10'end.';

var
  GL1: TEncoding;

// PowerShell -match: case-insensitive.
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Text(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, GL1);
end;

procedure Put(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText.Replace(CRLF, LF).Replace(LF, CRLF), GL1);
end;

function IdOf(const pR: TC4Res; const pPattern: string): string;
begin
  var Mt: TMatch:= TRegEx.Match(pR.Out, '(?m)^\[(\d+)\] ' + pPattern, [roIgnoreCase]);
  Result:= '';
  if Mt.Success then
    Result:= Mt.Groups[1].Value;
end;

function PlanOf(const pR: TC4Res): string;
begin
  var Mt: TMatch:= TRegEx.Match(pR.Out, '(?m)^# plan ([0-9a-f]{16})$', [roIgnoreCase]);
  Result:= 'none';
  if Mt.Success then
    Result:= Mt.Groups[1].Value;
end;

function Cat(const pA, pB: array of string): TArray<string>;
begin
  Result:= [];
  for var S: string in pA do
    Result:= Result + [S];
  for var S: string in pB do
    Result:= Result + [S];
end;

// A multi-line column of one DL_FIELDS_INFO record, put right after its header.
function AddBody(const pText, pKey, pCol: string; const pLines: array of string): string;
begin
  var Head: string:= '[DL_FIELDS_INFO ' + pKey + ']' + CRLF;
  var I: Integer:= pText.IndexOf(Head);
  if I < 0 then
    raise Exception.Create('FATAL: no record ' + pKey);  // dl:ok raise-bare-exception@c94e -- REVIEWED 2026-12-18 TESTCONVBT: test setup failure: a plain Exception with the message ends the set-up, like the runner FATAL
  var Add: string:= pCol + ':' + CRLF;
  for var L: string in pLines do
    Add:= Add + ' |' + L + CRLF;
  Result:= pText.Substring(0, I + Length(Head)) + Add + pText.Substring(I + Length(Head));
end;

procedure TDLT2i1V155Dfmwrite2Test.Ck(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function TDLT2i1V155Dfmwrite2Test.Eng(const pArgs: array of string): TC4Res;
begin
  Result:= FFx.Run(pArgs);
  Result.Out:= TT2i.Lf(Result.Out);
end;

function TDLT2i1V155Dfmwrite2Test.Wd(const pMore: array of string; const pDfm, pRepo: string): TC4Res;
begin
  Result:= Eng(Cat(['repo', 'write-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'repo-to-dfm'], pMore));
end;

procedure TDLT2i1V155Dfmwrite2Test.PutSel(const pR: TC4Res; const pIds: array of string);
begin
  var Ids: string:= '';
  for var I: Integer:= 0 to High(pIds) do
    Ids:= Ids + (if I > 0 then LF else '') + pIds[I];
  TT2i.WriteUtf8(FSel, '# plan ' + PlanOf(pR) + LF + Ids, False);
end;

function TDLT2i1V155Dfmwrite2Test.NewForms(const pName: string): string;
begin
  Result:= TPath.Combine(FFx.Work, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas', 'AllKindsLoad.dpr'] do
    TFile.Copy(TPath.Combine(FSrc, F), TPath.Combine(Result, F));
end;

// Compiles the form in a folder (gated), runs its loader and returns the loader output (LF lines).
function TDLT2i1V155Dfmwrite2Test.BuildForm(const pDir: string): string;
begin
  // the loader also prints the display text of QTY and PRICE (their OnGetText, when there is one)
  var Dpr: string:= TPath.Combine(pDir, 'AllKindsLoad.dpr');
  Put(Dpr, Text(Dpr).Replace('      Writeln(''columns=''', '      Writeln(''gettext='', Assigned(GForm.memOrders.FieldByName(''QTY'').OnGetText), ''|'', GForm.memOrders.FieldByName(''QTY'').DisplayText);' + LF +
    '      if GForm.memOrders.FindField(''PRICE'') <> nil then' + LF +
    '        Writeln(''price='', Assigned(GForm.memOrders.FieldByName(''PRICE'').OnGetText), ''|'', GForm.memOrders.FieldByName(''PRICE'').DisplayText);' + LF +
    '      Writeln(''columns='''));
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_dfmwrite_form_local.bat'), [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
  begin
    var Es: string:= '';
    var N: Integer:= 0;
    for var L: string in TT4e3.Lines(B.Both) do
      if (N < 3) and TT4e3.Rx(L, 'Error|Fatal') then  // dl:ok magic-literal@a80d -- REVIEWED 2026-12-18 TESTCONVBT: the runner reports the first three compiler error lines
      begin
        Es:= Es + (if N > 0 then ' / ' else '') + L;
        Inc(N);
      end;
    Exit('BUILD FAILED ' + Es);
  end;
  Result:= TT4e3.RunExe(TPath.Combine(pDir, 'AllKindsLoad.exe'), [], FFx.Work).StdOut.Replace(CRLF, LF).TrimRight([#10]);
end;

// A form whose memOrders is pClass; the project folder (the one holding _D-RAG) carries the setting fieldrepo.bde when pPolicy is not empty.
function TDLT2i1V155Dfmwrite2Test.NewBdeForms(const pName, pPolicy, pClass: string): string;
begin
  var P: string:= TPath.Combine(FFx.Work, pName);
  var D: string:= TPath.Combine(P, 'f');
  TDirectory.CreateDirectory(D);
  for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas'] do
    Put(TPath.Combine(D, F), Text(TPath.Combine(FSrc, F)).Replace('memOrders: TFDMemTable', 'memOrders: ' + pClass));
  TDirectory.CreateDirectory(TPath.Combine(P, '_D-RAG'));
  if pPolicy <> '' then
    TT2i.WriteUtf8(TPath.Combine(P, '_D-RAG\drag-lint-project.json'), '{"fieldrepo": {"bde": "' + pPolicy + '"}}', False);
  Result:= TPath.Combine(D, 'uAllKinds.dfm');
end;

// A BDE form plus a unit declaring descendants of TQuery / TFDMemTable; indexed unless pIndex is False.
function TDLT2i1V155Dfmwrite2Test.NewIndexed(const pName, pClass: string; pIndex: Boolean): string;
begin
  Result:= NewBdeForms(pName, 'none', pClass);
  var P: string:= TPath.GetDirectoryName(TPath.GetDirectoryName(Result));
  Put(TPath.Combine(P, 'uMyData.pas'), UnitMyData);
  if pIndex then
    Eng(['index', P, '--db', TPath.Combine(P, '_D-RAG\' + pName + '.sqlite')]);
end;

procedure TDLT2i1V155Dfmwrite2Test.PartEvents;
begin
  var Forms: string:= NewForms('ev');
  var Dfm: string:= TPath.Combine(Forms, 'uAllKinds.dfm');
  var Pas: string:= TPath.Combine(Forms, 'uAllKinds.pas');
  var R: TC4Res:= Wd([], Dfm, FY);
  Ck('E1a a missing handler is an unchecked insert', (R.Code = 0) and Rx(R.Out, '\] insert uAllKinds\.dfm memOrdersQTY OnGetText:  -> memOrdersQTYGetText\n  \(unchecked\)'), R.Out);
  Ck('E1b only for a field with a body', TRegEx.Matches(R.Out, '(?m)^\[\d+\] insert .* On\w+:').Count = 1, R.Out);
  var Ra: TC4Res:= Wd(['--apply'], Dfm, FY);
  Ck('E2 --apply leaves the event out', (Ra.Code = 0) and not Text(Dfm).Contains('OnGetText') and not Text(Pas).Contains('GetText'), Ra.Out);
  var OldDfm: string:= Text(Dfm);  // the checked property changes are in now
  var OldPas: string:= Text(Pas);
  R:= Wd([], Dfm, FY);
  var Id: string:= IdOf(R, 'insert uAllKinds\.dfm memOrdersQTY OnGetText');
  FSel:= TPath.Combine(FFx.Work, 'e3.sel');
  PutSel(R, [Id]);
  var Rs: TC4Res:= Wd(Cat(['--select'], [FSel]), Dfm, FY);
  var Nd: string:= Text(Dfm);
  var Np: string:= Text(Pas);
  Ck('E3a --select: the DFM assigns the handler', (Rs.Code = 0) and Rx(Nd, '      FieldName = ''QTY''\r\n      Visible = False\r\n      OnGetText = memOrdersQTYGetText\r\n      DisplayFormat = '), Rs.Out + LF + Nd);
  Ck('E3b the declaration after the components', Rx(Np, '    Image: TImage;\r\n    procedure memOrdersQTYGetText\(Sender: TField; var Text: string; DisplayText: Boolean\);\r\n  private\r\n'), Np);
  Ck('E3c the method: DLFR region, the macro is the component',
    Rx(Np, '(?s)procedure TfrmAllKinds\.memOrdersQTYGetText\(Sender: TField; var Text: string; DisplayText: Boolean\);\r\nbegin\r\n  \{\$REGION ''DLFR memOrdersQTY\.OnGetText[^\r\n]*\r\n.*Text := ''Q'' \+ memOrdersQTY\.AsString\r\n.*\{\$ENDREGION[^\r\n]*\r\nend;\r\n\r\nend\.') and not Rx(Np, '\{\{'), Np);
  var Keep: string:= TRegEx.Replace(Np, '(?m)^    procedure memOrdersQTYGetText[^\r\n]*\r\n', '', [roIgnoreCase]);
  Keep:= TRegEx.Replace(Keep, '(?s)procedure TfrmAllKinds\.memOrdersQTYGetText.*?\r\nend;\r\n\r\n', '', [roIgnoreCase]);
  Ck('E3d nothing else in the unit and the DFM', (Keep = OldPas) and (Nd.Replace('      OnGetText = memOrdersQTYGetText' + CRLF, '') = OldDfm), Keep);
  var R2: TC4Res:= Wd([], Dfm, FY);
  Ck('E3e a second plan: the handler is there, no event change', (R2.Code = 0) and not Rx(R2.Out, 'OnGetText:'), R2.Out);
  var Rg: TC4Res:= Eng(['repo', 'gen-handlers', '--repo', FY, '--dfm', Dfm, '--dataset', 'memOrders']);
  Ck('E3g repo gen-handlers finds the new region current', (Rg.Code = 0) and Rx(Rg.Out, 'unchanged memOrdersQTY\.OnGetText \(TfrmAllKinds\.memOrdersQTYGetText\)') and Rx(Rg.Out, ' 0 to write, '), Rg.Out);
  var After: string:= BuildForm(Forms);
  Ck('E3f the form compiles, loads and the handler runs', Rx(After, 'LOADED') and Rx(After, '(?m)^gettext=TRUE\|Q5\r?$'), After);
  // a new field brings its event
  var Nf: string:= NewForms('newfield');
  var Ndfm: string:= TPath.Combine(Nf, 'uAllKinds.dfm');
  R:= Wd(NamesAll, Ndfm, FY);
  var Ins: string:= IdOf(R, 'insert uAllKinds\.dfm memOrdersPRICE:  ->');
  var Ev: string:= IdOf(R, EvPrice);
  Ck('E4a the new field and its event, the event unchecked', (Ins <> '') and (Ev <> '') and Rx(R.Out, 'memOrdersPRICE OnGetText:  -> memOrdersPRICEGetText\n  \(unchecked\)'), R.Out);
  PutSel(R, [Ev]);
  Rs:= Wd(Cat(NamesAll, ['--select', FSel]), Ndfm, FY);
  Ck('E4b the event without its field is refused', (Rs.Code = 2) and Rx(Rs.Out, 'change ' + Ev + ' needs change ' + Ins), Rs.Out);
  PutSel(R, [Ins, Ev]);
  Rs:= Wd(Cat(NamesAll, ['--select', FSel]), Ndfm, FY);
  Nd:= Text(Ndfm);
  Np:= Text(TPath.Combine(Nf, 'uAllKinds.pas'));
  Ck('E4c field and event written', (Rs.Code = 0) and Rx(Nd, '(?s)object memOrdersPRICE: TCurrencyField\r\n[^\r\n]*FieldName = ''PRICE''\r\n.*OnGetText = memOrdersPRICEGetText\r\n') and
    Rx(Np, 'memOrdersPRICE: TCurrencyField;\r\n(    [^\r\n]*\r\n)*    procedure memOrdersPRICEGetText\('), Rs.Out + LF + Nd + LF + Np);
  After:= BuildForm(Nf);
  Ck('E4d the form loads, the new field has its handler', Rx(After, 'LOADED') and Rx(After, '(?m)^price=TRUE\|P'), After);
  // a name the unit already has
  var Cf: string:= NewForms('clash');
  var Cpas: string:= TPath.Combine(Cf, 'uAllKinds.pas');
  Put(Cpas, Text(Cpas).Replace('    function Used: Integer;', '    function Used: Integer;' + LF + '    function memOrdersQTYGetText: Integer;'));
  R:= Wd([], TPath.Combine(Cf, 'uAllKinds.dfm'), FY);
  Ck('E5 a name the unit already has: BLOCKED', Rx(R.Out, 'memOrdersQTY OnGetText:  -> memOrdersQTYGetText\n  BLOCKED: uAllKinds\.pas: the unit already has memOrdersQTYGetText'), R.Out);
end;

procedure TDLT2i1V155Dfmwrite2Test.PartRemove;
begin
  // two fields whose names differ only by non-identifier characters get one handler name: the second is BLOCKED in the plan
  var C2: string:= TFile.ReadAllText(FBk, TEncoding.UTF8);
  var Pi: Integer:= C2.IndexOf('[DL_FIELDS_INFO ORDERS|PRICE]');
  var Qi: Integer:= C2.IndexOf('[DL_FIELDS_INFO ORDERS|QTY]');
  var Dup: string:= C2.Substring(Pi, Qi - Pi).Replace('ORDERS|PRICE', 'ORDERS|PRI-CE');
  C2:= C2.Substring(0, Qi) + Dup + C2.Substring(Qi);
  C2:= C2.Replace('#end DL_FIELDS_INFO 17', '#end DL_FIELDS_INFO 18');
  var Bk2: string:= TPath.Combine(FFx.Work, 'bk2.txt');
  TT2i.WriteUtf8(Bk2, C2, False);
  var Y2: string:= TPath.Combine(FFx.Work, 'y2.dlrepo');
  Eng(['repo', 'restore', '--repo', Y2, '--in', Bk2]);
  var Hf: string:= NewForms('handlerclash');
  var Hdfm: string:= TPath.Combine(Hf, 'uAllKinds.dfm');
  var Hpas: string:= TPath.Combine(Hf, 'uAllKinds.pas');
  var HOldDfm: string:= Text(Hdfm);
  var HOldPas: string:= Text(Hpas);
  var Hn: TArray<string>:= ['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,OLDCOL,USEDCOL,PRICE,PRI-CE'];
  var R: TC4Res:= Wd(Hn, Hdfm, Y2);
  Ck('E11a two fields with one handler name: the second event is BLOCKED naming both', Rx(R.Out, 'memOrdersPRICE OnGetText:  -> memOrdersPRICEGetText\n  \(unchecked\)') and
    Rx(R.Out, 'BLOCKED: ' + OneHandlerTwoFields + ': (PRICE and PRI-CE|PRI-CE and PRICE)'), R.Out);
  var All: TArray<string>:= [];
  for var Mt: TMatch in TRegEx.Matches(R.Out, '(?m)^\[(\d+)\] ') do
    All:= All + [Mt.Groups[1].Value];
  PutSel(R, All);
  var Rs: TC4Res:= Wd(Cat(Hn, ['--select', FSel]), Hdfm, Y2);
  Ck('E11b selecting the blocked event is refused, the files stay as they were', (Rs.Code = 2) and Rx(Rs.Out, 'change \d+ is blocked: ' + OneHandlerTwoFields) and
    (Text(Hdfm) = HOldDfm) and (Text(Hpas) = HOldPas), Rs.Out);
  // a unit that ends in `begin ... end.` -- the new method goes BEFORE that block
  for var Case_: Integer:= 0 to 1 do
  begin
    var Name: string:= (if Case_ = 0 then 'e12a' else 'e12b');
    var Tail: string:= (if Case_ = 0 then E12aTail else E12bTail).Replace(LF, CRLF);
    var Ef: string:= NewForms(Name);
    var Epas: string:= TPath.Combine(Ef, 'uAllKinds.pas');
    var Edfm: string:= TPath.Combine(Ef, 'uAllKinds.dfm');
    var Et: string:= Text(Epas);
    Put(Epas, Et.Substring(0, Et.LastIndexOf('end.')) + Tail + CRLF);
    R:= Wd([], Edfm, FY);
    PutSel(R, [IdOf(R, 'insert uAllKinds\.dfm memOrdersQTY OnGetText')]);
    Rs:= Wd(['--select', FSel], Edfm, FY);
    var Np: string:= Text(Epas);
    var At: Integer:= Np.IndexOf('procedure TfrmAllKinds.memOrdersQTYGetText(');
    var Block: Integer:= Np.LastIndexOf(CRLF + 'begin' + CRLF);
    var Ordered: Boolean:= (At > 0) and (At < Block);
    var BlockWhole: Boolean:= Np.EndsWith(Tail.Substring(Tail.LastIndexOf('begin' + CRLF + '  ')) + CRLF);
    Ck('E12 ' + (if Case_ = 0 then 'an initialization block written begin..end.' else 'nested begin / case / try before and inside it') +
      ': the method is written before the block, the block is whole',
      (Rs.Code = 0) and Ordered and BlockWhole and Np.Substring(0, At).EndsWith('end;' + CRLF + CRLF) and Rx(Np.Substring(At, Block - At), '(?s)^procedure TfrmAllKinds\.memOrdersQTYGetText\(.*?\r\nend;\r\n$'),
      Rs.Out + LF + Np.Substring(Max(0, Length(Np) - TailChars)));
  end;
end;

procedure TDLT2i1V155Dfmwrite2Test.PartBde;
begin
  // Q3(2): removing a field takes its grid items
  var Rf: string:= NewForms('remove');
  var Rdfm: string:= TPath.Combine(Rf, 'uAllKinds.dfm');
  var Rpas: string:= TPath.Combine(Rf, 'uAllKinds.pas');
  var ROld: string:= Text(Rdfm);
  var ROldPas: string:= Text(Rpas);
  var Names: TArray<string>:= ['--dataset', 'memOrders', '--names', 'ID,QTY,OLDCOL,USEDCOL'];
  var R: TC4Res:= Wd(Names, Rdfm, FY);
  var Col: string:= IdOf(R, 'delete uAllKinds\.dfm TreeNOTE: TcxDBTreeListColumn; DataBinding\.FieldName = ''NOTE'' -> \n  \(unchecked\)');
  var Fld: string:= IdOf(R, 'delete uAllKinds\.dfm memOrdersNOTE: [^\n]*\n  \(unchecked\)');
  Ck('E7 the tree-list column is a linked unchecked delete, the field is free', (Col <> '') and (Fld <> '') and (StrToIntDef(Col, 0) < StrToIntDef(Fld, 0)), R.Out);
  PutSel(R, [Fld]);
  var Rs: TC4Res:= Wd(Cat(Names, ['--select', FSel]), Rdfm, FY);
  Ck('E8 the field without its column is refused', (Rs.Code = 2) and Rx(Rs.Out, 'change ' + Fld + ' needs change ' + Col), Rs.Out);
  PutSel(R, [Col, Fld]);
  Rs:= Wd(Cat(Names, ['--select', FSel]), Rdfm, FY);
  var WantDfm: string:= TRegEx.Replace(TRegEx.Replace(ROld, '(?ms)^    object TreeNOTE: .*?^    end\r\n', ''), '(?ms)^    object memOrdersNOTE: .*?^    end\r\n', '');
  var WantPas: string:= ROldPas.Replace('    TreeNOTE: TcxDBTreeListColumn;' + CRLF, '').Replace('    memOrdersNOTE: TStringField;' + CRLF, '');
  Ck('E9a column and field go from the DFM and the unit, nothing else', (Rs.Code = 0) and (Text(Rdfm) = WantDfm) and (Text(Rpas) = WantPas), Rs.Out + LF + Text(Rdfm));
  var After: string:= BuildForm(Rf);
  Ck('E9b the form loads with one tree column', Rx(After, 'LOADED') and Rx(After, '(?m)^columns=2,1\r?$') and not Rx(After, 'memOrdersNOTE'), After);
  R:= Wd(['--dataset', 'memOrders', '--names', 'ID,NOTE,OLDCOL,USEDCOL'], TPath.Combine(NewForms('qty'), 'uAllKinds.dfm'), FY);
  Ck('E10 a column another property names: column and field BLOCKED', Rx(R.Out, 'delete uAllKinds\.dfm GridViewQTY: [^\n]*\n  BLOCKED: used in the DFM: GridView\.') and
    Rx(R.Out, 'delete uAllKinds\.dfm memOrdersQTY: [^\n]*\n  BLOCKED: its grid item GridViewQTY cannot be removed'), R.Out);
end;

procedure TDLT2i1V155Dfmwrite2Test.PartBdeBlocked;
begin
  // BDE policy per project (owner 2026-11-26, revised Q2): setting fieldrepo.bde = full | readonly | none; memOrders made a TTable
  var R: TC4Res;
  for var Case_: Integer:= 0 to 1 do
  begin
    var Policy: string:= (if Case_ = 0 then '' else 'full');
    var Bd: string:= NewBdeForms((if Case_ = 0 then 'bdedefault' else 'bdefull'), Policy);
    R:= Wd(BdeNames, Bd, FY);
    var Tag: string:= (if Case_ = 0 then 'no setting' else 'full');
    Ck('B1a BDE ' + Tag + ' : a field insert is planned as for FireDAC', (R.Code = 0) and Rx(R.Out, InsPrice + '\[') and not Rx(R.Out, NotBde), R.Out);
    Ck('B1b BDE ' + Tag + ' : the new handler and the grid item removal are unchecked, not blocked', Rx(R.Out, EvQty + '  \(unchecked\)') and Rx(R.Out, DelCol + '  \(unchecked\)'), R.Out);
    var Ra: TC4Res:= Wd(Cat(BdeNames, ['--apply']), Bd, FY);
    Ck('B1c BDE ' + Tag + ' : --apply writes the checked field insert (positive control of B2d)', (Ra.Code = 0) and Text(Bd).Contains('object memOrdersPRICE: TBCDField'), Ra.Out);
  end;
  for var Case_: Integer:= 0 to 1 do
  begin
    var Pol: string:= (if Case_ = 0 then 'readonly' else 'none');
    var Msg: string:= (if Case_ = 0 then ReadOnlyMsg else NoneMsg);
    var Bd: string:= NewBdeForms('bde' + Pol, Pol);
    R:= Wd(BdeNames, Bd, FY);
    Ck('B2a BDE ' + Pol + ': the field insert is BLOCKED', (R.Code = 0) and Rx(R.Out, InsPrice + '  BLOCKED: ' + Msg), R.Out);
    Ck('B2b BDE ' + Pol + ': the new handler is BLOCKED', Rx(R.Out, EvQty + '  BLOCKED: ' + Msg), R.Out);
    Ck('B2c BDE ' + Pol + ': the grid item removal is BLOCKED', Rx(R.Out, DelCol + '  BLOCKED: ' + Msg), R.Out);
    var Ra: TC4Res:= Wd(Cat(BdeNames, ['--apply']), Bd, FY);
    Ck('B2d BDE ' + Pol + ': --apply writes none of them', (Ra.Code = 0) and not Text(Bd).Contains('memOrdersPRICE') and not Text(Bd).Contains('OnGetText') and Text(Bd).Contains('object TreeNOTE'), Ra.Out);
  end;
  R:= Wd(BdeNames, NewBdeForms('fdreadonly', 'readonly', 'TFDMemTable'), FY);
  Ck('B3 positive control: readonly leaves a FireDAC dataset alone', (R.Code = 0) and Rx(R.Out, InsPriceFd + '\[') and not Rx(R.Out, NotBde), R.Out);
  // R-155-BDE (owner 2026-11-26): readonly / none also refuse DELETING a persistent field (OLDCOL: no grid item); full (and no setting) still plans it
  for var Case_: Integer:= 0 to 2 do
  begin
    var Pol: string:= B5Pols[Case_];
    var Want: string:= (if Case_ = 0 then '\(unchecked\)' else 'BLOCKED: ' + (if Case_ = 1 then ReadOnlyMsg else NoneMsg));
    R:= Wd(BdeDelNames, NewBdeForms('bde5' + Pol, Pol), FY);
    Ck('B5 BDE ' + Pol + ': deleting a persistent field is ' + Want, (R.Code = 0) and Rx(R.Out, DelOld + '  ' + Want), R.Out);
  end;
  R:= Wd(BdeDelNames, NewBdeForms('bde5fd', 'readonly', 'TFDMemTable'), FY);
  Ck('B5c positive control: readonly leaves the field delete of a FireDAC dataset alone', (R.Code = 0) and Rx(R.Out, DelOld + '  \(unchecked\)'), R.Out);
  R:= Wd(BdeNames, NewBdeForms('bdebad', 'readwrite'), FY);
  Ck('B4 an unknown fieldrepo.bde value is refused (exit 1, names the key)', (R.Code = 1) and Rx(R.Out, 'fieldrepo\.bde'), R.Out);
end;

procedure TDLT2i1V155Dfmwrite2Test.PartBdeProject;
begin
  // the policy must not fail open. B6: a form outside every project tree, the repository inside a project: the repository's project decides
  var Rp: string:= TPath.Combine(FFx.Work, 'rp');
  TDirectory.CreateDirectory(TPath.Combine(Rp, '_D-RAG'));
  TT2i.WriteUtf8(TPath.Combine(Rp, '_D-RAG\drag-lint-project.json'), '{"fieldrepo": {"bde": "readonly"}}', False);
  var RpRepo: string:= TPath.Combine(Rp, 'y.dlrepo');
  TFile.Copy(FY, RpRepo);
  var Od: string:= TPath.Combine(FFx.Work, 'outside\f');
  TDirectory.CreateDirectory(Od);
  for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas'] do
    Put(TPath.Combine(Od, F), Text(TPath.Combine(FSrc, F)).Replace('memOrders: TFDMemTable', 'memOrders: TTable'));
  var OdDfm: string:= TPath.Combine(Od, 'uAllKinds.dfm');
  var R: TC4Res:= Wd(BdeNames, OdDfm, RpRepo);
  Ck('B6a a form outside the project tree: the project of the repository decides (insert BLOCKED)', (R.Code = 0) and Rx(R.Out, InsPrice + '  BLOCKED: ' + ReadOnlyMsg), R.Out);
  Ck('B6b the plan names the policy and where it is from', Rx(R.Out, '(?m)^bde policy readonly for uAllKinds\.dfm: fieldrepo\.bde of .*\\rp\\_D-RAG'), R.Out);
  R:= Wd(BdeNames, OdDfm, FY);
  Ck('B6c control: no project anywhere -> full, and the plan SAYS it is the default for want of a project', (R.Code = 0) and not Rx(R.Out, NotBde) and
    Rx(R.Out, '(?m)^bde policy full for uAllKinds\.dfm: default: no (project folder|fieldrepo\.bde in) '), R.Out);
  var Rj: TC4Res:= Wd(Cat(BdeNames, ['--json']), OdDfm, RpRepo);
  var Last: string:= '';
  for var L: string in TT4e3.Lines(Rj.Out) do
    if L.StartsWith('{') then
      Last:= L;
  var Count: Integer:= 0;
  var Pol: string:= '';
  var DfmName: string:= '';
  var Src: string:= '';
  var Jv: TJSONValue:= TJSONObject.ParseJSONValue(Last);
  try
    if Jv is TJSONObject then
    begin
      var B: TJSONValue:= TJSONObject(Jv).GetValue('bde');
      var One: TJSONObject:= nil;
      if B is TJSONArray then
      begin
        Count:= TJSONArray(B).Count;
        if Count > 0 then
          One:= TJSONArray(B).Items[0] as TJSONObject;
      end
      else if B is TJSONObject then
      begin
        Count:= 1;
        One:= TJSONObject(B);
      end;
      if (Count = 1) and (One <> nil) then
      begin
        Pol:= One.GetValue<string>('policy', '');
        DfmName:= One.GetValue<string>('dfm', '');
        Src:= One.GetValue<string>('source', '');
      end;
    end;
  finally
    Jv.Free;
  end;
  Ck('B6d --json carries it: bde[].dfm / policy / source', (Count = 1) and SameText(Pol, 'readonly') and DfmName.ToLower.EndsWith('uallkinds.dfm') and Src.ToLower.StartsWith('fieldrepo.bde of '), Rj.Out);
  // B8: a value that is not a string is refused, not read as full
  var BadNo: Integer:= 0;
  for var Bad: string in BadValues do
  begin
    Inc(BadNo);
    var Bd: string:= NewBdeForms('bdetype' + IntToStr(BadNo), '');
    TT2i.WriteUtf8(TPath.Combine(TPath.GetDirectoryName(TPath.GetDirectoryName(Bd)), '_D-RAG\drag-lint-project.json'), '{"fieldrepo": {"bde": ' + Bad + '}}', False);
    R:= Wd(BdeNames, Bd, FY);
    Ck('B8 fieldrepo.bde = ' + Bad + ' (not a string) is refused: exit 1, names the key, plans nothing', (R.Code = 1) and Rx(R.Out, 'fieldrepo\.bde') and not Rx(R.Out, '# plan '), R.Out);
  end;
  // B9: two forms of two projects in one run: each has the policy of its own project
  var B9full: string:= NewBdeForms('b9full', 'full');
  var B9ro: string:= NewBdeForms('b9ro', 'readonly');
  for var E: string in ['dfm', 'pas'] do
    TFile.Move(TPath.ChangeExtension(B9ro, E), TPath.Combine(TPath.GetDirectoryName(B9ro), 'uSecond.' + E));
  B9ro:= TPath.Combine(TPath.GetDirectoryName(B9ro), 'uSecond.dfm');
  R:= Wd([], B9full + ';' + B9ro, FY);
  Ck('B9a the first form (full): its new handler is offered', (R.Code = 0) and Rx(R.Out, EvQty + '  \(unchecked\)'), R.Out);
  Ck('B9b the second form (readonly): its new handler is BLOCKED -- the first file does not decide for it', Rx(R.Out, EvQty.Replace('uAllKinds', 'uSecond') + '  BLOCKED: BDE dataset: read only'), R.Out);
  Ck('B9c both policies are named', Rx(R.Out, '(?m)^bde policy full for uAllKinds\.dfm: ') and Rx(R.Out, '(?m)^bde policy readonly for uSecond\.dfm: '), R.Out);
  // B10 (#5): a class that DESCENDS from a BDE dataset, known from the project's index (type_ancestors)
  R:= Wd(BdeNames, NewIndexed('b10q', 'TMyQuery2', True), FY);
  Ck('B10a TMyQuery2 = class(TMyQuery) = class(TQuery), policy none: the insert is BLOCKED', (R.Code = 0) and Rx(R.Out, InsPrice + '  BLOCKED: ' + NoneMsg), R.Out);
  Ck('B10b the plan says the index was asked', Rx(R.Out, '(?m)^bde policy none for uAllKinds\.dfm: .*BDE classes: by name and \d+ descendant\(s\) from b10q\.sqlite'), R.Out);
  R:= Wd(BdeNames, NewIndexed('b10m', 'TMyMem', True), FY);
  Ck('B10c control: TMyMem = class(TFDMemTable) in the same index is left alone', (R.Code = 0) and Rx(R.Out, InsPriceFd + '\[') and not Rx(R.Out, NotBde), R.Out);
  R:= Wd(BdeNames, NewIndexed('b10n', 'TMyQuery2', False), FY);
  Ck('B10d no index: the descendant is NOT known, and the plan says the classes are by name only', (R.Code = 0) and not Rx(R.Out, NotBde) and
    Rx(R.Out, '(?m)^bde policy none for uAllKinds\.dfm: .*BDE classes: by name only \(no project index'), R.Out);
  R:= Wd(BdeNames, NewIndexed('b10w', 'TwwTable', False), FY);
  Ck('B10e no index: a well-known third-party BDE descendant (TwwTable) is known by name', (R.Code = 0) and Rx(R.Out, InsPrice + '  BLOCKED: ' + NoneMsg), R.Out);
end;

procedure TDLT2i1V155Dfmwrite2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2idfmw2');
  try
    FSrc:= TDLPaths.Repo('tests\fixtures\fieldrepo\dfmwrite');
    FSel:= TPath.Combine(FFx.Work, 'sel.txt');
    var X: string:= TPath.Combine(FFx.Work, 'x.dlrepo');
    Eng(['repo', 'init', '--repo', X]);
    Eng(['repo', 'seed-fb', '--ddl', TPath.Combine(FSrc, 'schema.sql'), '--repo', X, '--apply']);
    Eng(['repo', 'read-dfm', '--repo', X, '--dfm', TPath.Combine(FSrc, 'uFull.dfm'), '--direction', 'dfm-to-repo', '--apply']);
    FBk:= TPath.Combine(FFx.Work, 'bk.txt');
    Eng(['repo', 'backup', '--repo', X, '--out', FBk]);
    var T: string:= TFile.ReadAllText(FBk, TEncoding.UTF8);
    T:= AddBody(T, 'ORDERS|QTY', 'ONGETTEXT_BODY', ['if DisplayText then', '  Text := ''Q'' + {{QTY}}.AsString', 'else', '  Text := {{QTY}}.AsString;']);
    T:= AddBody(T, 'ORDERS|PRICE', 'ONGETTEXT_BODY', ['Text := ''P'' + Sender.AsString;']);
    TT2i.WriteUtf8(FBk, T, False);
    FY:= TPath.Combine(FFx.Work, 'y.dlrepo');
    var R: TC4Res:= Eng(['repo', 'restore', '--repo', FY, '--in', FBk]);
    Ck('E0 the repository with two OnGetText bodies', R.Code = 0, R.Out);
    PartEvents;
    PartRemove;
    PartBde;
    PartBdeBlocked;
    PartBdeProject;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT2i1V155Dfmwrite2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1V155Dfmwrite2Test.I1V155Dfmwrite2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Dfmwrite2Ids: TArray<string>;
begin
  Result:= ['E0 the repository with two OnGetText bodies', 'E1a a missing handler is an unchecked insert', 'E1b only for a field with a body',
    'E2 --apply leaves the event out', 'E3a --select: the DFM assigns the handler', 'E3b the declaration after the components',
    'E3c the method: DLFR region, the macro is the component', 'E3d nothing else in the unit and the DFM', 'E3e a second plan: the handler is there, no event change',
    'E3g repo gen-handlers finds the new region current', 'E3f the form compiles, loads and the handler runs', 'E4a the new field and its event, the event unchecked',
    'E4b the event without its field is refused', 'E4c field and event written', 'E4d the form loads, the new field has its handler',
    'E5 a name the unit already has: BLOCKED', 'E11a two fields with one handler name: the second event is BLOCKED naming both',
    'E11b selecting the blocked event is refused, the files stay as they were',
    'E12 an initialization block written begin..end.: the method is written before the block, the block is whole',
    'E12 nested begin / case / try before and inside it: the method is written before the block, the block is whole',
    'E7 the tree-list column is a linked unchecked delete, the field is free', 'E8 the field without its column is refused',
    'E9a column and field go from the DFM and the unit, nothing else', 'E9b the form loads with one tree column',
    'E10 a column another property names: column and field BLOCKED'];
  for var Tag: string in ['no setting', 'full'] do
    Result:= Result + ['B1a BDE ' + Tag + ' : a field insert is planned as for FireDAC',
      'B1b BDE ' + Tag + ' : the new handler and the grid item removal are unchecked, not blocked',
      'B1c BDE ' + Tag + ' : --apply writes the checked field insert (positive control of B2d)'];
  for var Pol: string in ['readonly', 'none'] do
    Result:= Result + ['B2a BDE ' + Pol + ': the field insert is BLOCKED', 'B2b BDE ' + Pol + ': the new handler is BLOCKED',
      'B2c BDE ' + Pol + ': the grid item removal is BLOCKED', 'B2d BDE ' + Pol + ': --apply writes none of them'];
  Result:= Result + ['B3 positive control: readonly leaves a FireDAC dataset alone', 'B5 BDE full: deleting a persistent field is \(unchecked\)',
    'B5 BDE readonly: deleting a persistent field is BLOCKED: ' + ReadOnlyMsg, 'B5 BDE none: deleting a persistent field is BLOCKED: ' + NoneMsg,
    'B5c positive control: readonly leaves the field delete of a FireDAC dataset alone', 'B4 an unknown fieldrepo.bde value is refused (exit 1, names the key)',
    'B6a a form outside the project tree: the project of the repository decides (insert BLOCKED)', 'B6b the plan names the policy and where it is from',
    'B6c control: no project anywhere -> full, and the plan SAYS it is the default for want of a project', 'B6d --json carries it: bde[].dfm / policy / source'];
  for var Bad: string in BadValues do
    Result:= Result + ['B8 fieldrepo.bde = ' + Bad + ' (not a string) is refused: exit 1, names the key, plans nothing'];
  Result:= Result + ['B9a the first form (full): its new handler is offered', 'B9b the second form (readonly): its new handler is BLOCKED -- the first file does not decide for it',
    'B9c both policies are named', 'B10a TMyQuery2 = class(TMyQuery) = class(TQuery), policy none: the insert is BLOCKED', 'B10b the plan says the index was asked',
    'B10c control: TMyMem = class(TFDMemTable) in the same index is left alone', 'B10d no index: the descendant is NOT known, and the plan says the classes are by name only',
    'B10e no index: a well-known third-party BDE descendant (TwwTable) is known by name'];
end;

initialization
  GL1:= TEncoding.GetEncoding(28591);  // dl:ok magic-literal@63ba, large-magic-number@63ba -- REVIEWED 2026-12-18 TESTCONVBT: ISO 8859-1 code page, the runner reads and writes the forms as Latin1
  TC4Registry.Add('I1V155Dfmwrite2Check', Dfmwrite2Ids);
  TDUnitX.RegisterTestFixture(TDLT2i1V155Dfmwrite2Test);

finalization
  GL1.Free;

end.
