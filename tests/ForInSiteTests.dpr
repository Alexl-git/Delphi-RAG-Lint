program ForInSiteTests;
{$APPTYPE CONSOLE}
{ 1.61 EXTFIX (E6 c): DRagLint.Core.Model.IsForInImplicitSite with the receiver. The parser spans the three
  implied for-in refs (call GetEnumerator, call MoveNext, member-access Current) on the ITERABLE; the
  text-only test calls a ref implicit when the text at its column is not the member's name. An iterable
  literally named Current / MoveNext / GetEnumerator defeated it: the real implied ref read as explicit,
  so the resolver left it unbound and rename treated the loop as a use. Built by
  tests\autotest\run_forin_site.ps1 (dcc64, engine src folders on -U). }
uses
  System.SysUtils,
  DRagLint.Core.Model;

var
  Failed: Integer = 0;

procedure Check(const AName: string; AOk: Boolean);
begin
  if AOk then Writeln('  [PASS] ', AName)
  else
  begin
    Writeln('  [FAIL] ', AName);
    Inc(Failed);
  end;
end;

const
  LCur  = '  for I in Current do';
  LMove = '  for I in MoveNext do';
  LGet  = '  for I in GetEnumerator do';
  LCurQ = '  for I in Current.Items do';
  LItem = '  for I in FItems do';
  LList = '  for I in CurrentList do';
  LExpE = '  if E.MoveNext then I := E.Current;';
  LExpG = '  I := L.GetEnumerator().Current;';
  LExpC = '  I := Current.GetEnumerator().Current;';
  LExpS = '  E := GetEnumerator.GetEnumerator;';
  LBare = '  E := GetEnumerator;';
  { the iterable starts at column 12 on every for-in line above }
  CIter = 12;

begin
  { the defect: an iterable named like the member }
  Check('N1 member-access Current over an iterable named Current is implicit',
    IsForInImplicitSite('Current', 'Current.GetEnumerator()', LCur, CIter));
  Check('N2 call MoveNext over an iterable named MoveNext is implicit',
    IsForInImplicitSite('MoveNext', 'MoveNext.GetEnumerator()', LMove, CIter));
  Check('N3 call GetEnumerator over an iterable named GetEnumerator is implicit',
    IsForInImplicitSite('GetEnumerator', 'GetEnumerator', LGet, CIter));
  Check('N4 member-access Current over Current.Items is implicit',
    IsForInImplicitSite('Current', 'current.items.GetEnumerator()', LCurQ, CIter));
  { negative controls: explicit uses keep answering False }
  Check('NC1 the iterable''s own read of Current (receiver '''') is not implicit',
    not IsForInImplicitSite('Current', '', LCur, CIter));
  Check('NC2 explicit E.Current (receiver E) is not implicit',
    not IsForInImplicitSite('Current', 'E', LExpE, 29));
  Check('NC3 explicit E.MoveNext (receiver E) is not implicit',
    not IsForInImplicitSite('MoveNext', 'E', LExpE, 8));
  Check('NC4 explicit L.GetEnumerator().Current (after a dot) is not implicit',
    not IsForInImplicitSite('Current', 'L.GetEnumerator()', LExpG, 26));
  Check('NC5 explicit Current.GetEnumerator().Current (after a dot) is not implicit',
    not IsForInImplicitSite('Current', 'Current.GetEnumerator()', LExpC, 32));
  Check('NC6 explicit GetEnumerator.GetEnumerator, second word (after a dot) is not implicit',
    not IsForInImplicitSite('GetEnumerator', 'GetEnumerator', LExpS, 22));
  Check('NC7 a bare GetEnumerator call (receiver '''') is not implicit',
    not IsForInImplicitSite('GetEnumerator', '', LBare, 8));
  Check('NC8 a too-long receiver answers as the text-only test (False here)',
    not IsForInImplicitSite('Current', REF_RECEIVER_TOO_LONG, LCur, CIter));
  Check('NC9 MoveNext whose receiver lacks the enumerator suffix is not implicit',
    not IsForInImplicitSite('MoveNext', 'MoveNext', LMove, CIter));
  Check('NC10 an iterable that merely starts with the word (Currently) does not count',
    not IsForInImplicitSite('Current', 'Currently.GetEnumerator()', LCur, CIter));
  { positive controls: what the text-only test already answered stays }
  Check('PC1 Current over FItems is implicit', IsForInImplicitSite('Current', 'FItems.GetEnumerator()', LItem, CIter));
  Check('PC2 Current over CurrentList is implicit', IsForInImplicitSite('Current', 'CurrentList.GetEnumerator()', LList, CIter));
  Check('PC3 another name is never implicit', not IsForInImplicitSite('Items', 'Current', LCur, CIter));
  Check('PC4 text-only overload unchanged: Current over FItems', IsForInImplicitSite('Current', LItem, CIter));
  if Failed = 0 then Writeln('RESULT: PASS') else Writeln('RESULT: FAIL (', Failed, ')');
  ExitCode:= if Failed = 0 then 0 else 1;
end.