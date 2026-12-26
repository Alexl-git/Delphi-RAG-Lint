unit DRagLint.Site.BaseMembers;

{ drag-lint 2.9: the members a class page inherits, by base. The entries stand on the page of the base; here is one link for each
  name. A base outside the project is named, its members are not in the index. }

interface

uses
  DRagLint.Site.Model;

type
  /// <summary>A base class as a link, or as code when it has no page.</summary>
  TSiteBaseLink = reference to function(const pBase: TSiteAncestor): string;

/// <summary>The section "Inherited members" of a class or interface page.</summary>
/// <param name="pModel">The site.</param>
/// <param name="pPage">The page.</param>
/// <param name="pPrefix">What leads from the page to the root of the site.</param>
/// <param name="pLink">Shows a base class.</param>
/// <returns>'' when the type names no base of its own kind.</returns>
/// <remarks>The nearest base first. A name stands once: a base does not repeat what a nearer class declares, overloads are one name.
/// Private members are not on the pages and not here.</remarks>
function InheritedMembersHtml(pModel: TSiteModel; pPage: TSitePage; const pPrefix: string; const pLink: TSiteBaseLink): string;

implementation

uses
  System.SysUtils, System.Character, System.Generics.Collections, DRagLint.Site.Html;

const
  LF = #10;
  INTERFACE_KIND = 'interface';

{ a class that names only an interface: the index may not know the kind of a name outside the project }
function IsInterfaceName(const pBase: TSiteAncestor): Boolean;
begin
  if SameText(pBase.Kind, INTERFACE_KIND) then
    Exit(True);
  var Name:= pBase.Name.Substring(pBase.Name.LastIndexOf('.') + 1);
  Result:= (Length(Name) > 1) and (Name[1] = 'I') and Name[2].IsUpper;
end;

{ a class has one base class, an interface one base interface; the interfaces of a class give it no members }
function BaseOf(pModel: TSiteModel; pPage: TSitePage; out pBase: TSiteAncestor): TSitePage;
begin
  pBase:= Default(TSiteAncestor);
  Result:= nil;
  for var A in pPage.Ancestors do
  begin
    Result:= pModel.Find(A.QName);
    if Assigned(Result) and not SameText(Result.Kind, pPage.Kind) then
      Exit(nil);  { the first name is an interface: the base is TObject }
    pBase:= A;
    Exit;
  end;
end;

function InheritedMembersHtml(pModel: TSiteModel; pPage: TSitePage; const pPrefix: string; const pLink: TSiteBaseLink): string;
begin
  Result:= '';
  var Names:= TDictionary<string, Boolean>.Create;
  var Pages:= TDictionary<TSitePage, Boolean>.Create;
  try
    for var M in pPage.Members do
      Names.AddOrSetValue(LowerCase(M.Name), True);
    Pages.Add(pPage, True);
    var At:= pPage;
    while Assigned(At) do
    begin
      var Base: TSiteAncestor;
      var Next:= BaseOf(pModel, At, Base);
      if Base.Name = '' then
        Break;
      if not Assigned(Next) then
      begin
        if SameText(pPage.Kind, INTERFACE_KIND) or not IsInterfaceName(Base) then
          Result:= Result + '<p class="note">The members of ' + pLink(Base) + ' are not listed: it ' +
            (if pModel.TotalPages > pModel.Pages.Count then 'has no page here' else 'is outside the project') + '.</p>' + LF;
        Break;
      end;
      if Pages.ContainsKey(Next) then
        Break;  { code that does not compile: a circle }
      Pages.Add(Next, True);
      var Items: TArray<string>:= [];
      for var M in Next.Members do
        if not Names.ContainsKey(LowerCase(M.Name)) then
        begin
          Names.Add(LowerCase(M.Name), True);
          Items:= Items + ['<a href="' + HtmlEscape(pPrefix + Next.Url + '#' + M.Anchor) + '">' + HtmlEscape(M.Name) + '</a>'];
        end;
      if Length(Items) > 0 then
        Result:= Result + '<p class="rel inherited"><span class="doc-label">from</span> ' + pLink(Base) + ': ' + string.Join(', ', Items) + '</p>' + LF;
      At:= Next;
    end;
    if Result <> '' then
      Result:= '<h2>Inherited members</h2>' + LF + Result;
  finally
    Pages.Free;
    Names.Free;
  end;
end;

end.