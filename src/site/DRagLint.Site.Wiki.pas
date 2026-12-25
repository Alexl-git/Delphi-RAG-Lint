unit DRagLint.Site.Wiki;

{ drag-lint 2.1 -- what joins more pages to the API reference site: the pages that stand before the unit and class pages, and
  the links that lead from those pages back. DRagLint.Site.Generator asks a TSiteWiki; it does not know where the texts
  come from. DRagLint.Explorer.Wiki is the one that exists. }

interface

uses
  DRagLint.Site.Model, DRagLint.Site.Chart;

const
  /// <summary>The page folder of area pages, relative to the site root.</summary>
  SITE_AREAS_DIR = 'areas';
  /// <summary>The first page: the overview of a wiki, the hub of a plain site.</summary>
  SITE_INDEX_FILE = 'index.html';
  /// <summary>The map and the tour of a wiki, relative to the site root.</summary>
  SITE_MAP_FILE = 'map.html';
  /// <summary>The hub with the list of all units and classes, in a wiki.</summary>
  SITE_REFERENCE_FILE = 'reference.html';

type
  /// <summary>One more page of the site.</summary>
  TSiteWikiPage = record
    /// <summary>File relative to the site root, with '/'.</summary>
    Url: string;
    /// <summary>Plain text for the browser tab.</summary>
    Title: string;
    /// <summary>A whole HTML document that is written as it is; the other fields but Url are then not used.</summary>
    Document: string;
    /// <summary>Plain name under which the search finds the page; '' = not in the search.</summary>
    SearchName: string;
    /// <summary>Plain text the search shows beside the name.</summary>
    SearchText: string;
    /// <summary>What the search calls the page; '' = area.</summary>
    SearchKind: string;
    /// <summary>Plain text whose words the search finds too; not in search-index.json.</summary>
    SearchBody: string;
    /// <summary>HTML inside the header element.</summary>
    Header: string;
    /// <summary>HTML before the chart.</summary>
    Intro: string;
    /// <summary>True lays Chart out between Intro and Body.</summary>
    HasChart: Boolean;
    /// <summary>The chart; its links are relative to the page.</summary>
    Chart: TSiteChart;
    /// <summary>HTML after the chart.</summary>
    Body: string;
  end;

  /// <summary>Gives the generator the pages and links that turn the reference site into a wiki.</summary>
  /// <remarks>
  /// The generator calls Prepare once, then the others in any order. All HTML is ready to write: the texts in it are
  /// escaped. Same index, same answers.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Explorer.Wiki.pas), declaration (DRagLint.Site.Generator.pas)</para>
  /// <para>Used in units: DRagLint.Explorer.Wiki, DRagLint.Site.Generator</para>
  /// <para>Directives: abstract</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSiteWiki = class abstract
  public
    /// <summary>Gets the pages that exist, to link to them.</summary>
    /// <param name="pModel">The loaded model; the caller owns it and keeps it until the last call.</param>
    procedure Prepare(pModel: TSiteModel); virtual; abstract;
    /// <summary>The pages to write besides the unit and class pages.</summary>
    /// <returns>The pages, in a fixed order; the Url of each is unique.</returns>
    function Pages: TArray<TSiteWikiPage>; virtual; abstract;
    /// <summary>The first part of the path shown above a unit or class page.</summary>
    /// <param name="pPage">A unit or class page.</param>
    /// <returns>HTML links from the overview down to the area, for a page one folder down.</returns>
    function Trail(pPage: TSitePage): string; virtual; abstract;
    /// <summary>The links at the end of that line, for example to the map.</summary>
    /// <param name="pPage">A unit or class page.</param>
    /// <returns>HTML for a page one folder down.</returns>
    function SideLinks(pPage: TSitePage): string; virtual; abstract;
    /// <summary>A description for a page without a DocInsight summary.</summary>
    /// <param name="pPage">A unit or class page.</param>
    /// <returns>HTML, or '' when the page has its own summary or no other text is known.</returns>
    function Lead(pPage: TSitePage): string; virtual; abstract;
  end;

implementation

end.
