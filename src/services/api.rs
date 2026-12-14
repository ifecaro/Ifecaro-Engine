use crate::constants::config::{base_api_url, CHAPTERS, PARAGRAPHS};
use crate::contexts::paragraph_context::{Paragraph, ParagraphData};
use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct ChapterData {
    pub items: Vec<Chapter>,
}

#[derive(Debug, Serialize, Deserialize, Clone, PartialEq)]
pub struct Chapter {
    pub id: String,
    pub title: String,
    pub order: i32,
}

// API error types
#[allow(dead_code)]
#[derive(Debug, Clone)]
pub enum ApiError {
    NetworkError(String),
    ParseError(String),
    NotFound,
    ServerError(u16),
}

// API result type
#[allow(dead_code)]
pub type ApiResult<T> = Result<T, ApiError>;

impl std::fmt::Display for ApiError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::NetworkError(message) | Self::ParseError(message) => f.write_str(message),
            Self::NotFound => f.write_str("Not found"),
            Self::ServerError(status) => write!(f, "HTTP {status}"),
        }
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ListPage<T> {
    items: Vec<T>,
    page: Option<usize>,
    per_page: Option<usize>,
    total_items: Option<usize>,
    total_pages: Option<usize>,
}

#[derive(Default)]
struct Pagination {
    totals: Option<(usize, usize)>,
}

impl Pagination {
    // Older single-page fixtures have only "items". A partial or contradictory
    // envelope must not make an incomplete story look like a valid ending.
    fn has_more<T>(&mut self, requested: usize, page: &ListPage<T>) -> ApiResult<bool> {
        let invalid = || {
            ApiError::ParseError(format!(
                "Invalid or inconsistent pagination on page {requested}"
            ))
        };
        let (number, size, total, pages) =
            match (page.page, page.per_page, page.total_items, page.total_pages) {
                (None, None, None, None) if requested == 1 => return Ok(false),
                (Some(n), Some(size), Some(total), Some(pages)) => (n, size, total, pages),
                _ => return Err(invalid()),
            };
        if number != requested
            || size == 0
            || number > pages.max(1)
            || !(pages == total.div_ceil(size) || total == 0 && pages == 1)
            || *self.totals.get_or_insert((size, total)) != (size, total)
        {
            return Err(invalid());
        }
        let remaining = total - (number - 1) * size;
        if page.items.len() != remaining.min(size) {
            return Err(invalid());
        }
        Ok(number < pages)
    }
}

/// Keep server ordering. Publish the collection only after all pages succeed.
pub(crate) async fn get_all_records<T: serde::de::DeserializeOwned>(
    client: &reqwest::Client,
    url: &str,
) -> ApiResult<Vec<T>> {
    let mut pagination = Pagination::default();
    let mut records = Vec::new();
    let mut number = 1;
    loop {
        let page_url = format!("{url}?page={number}");
        let response = client
            .get(&page_url)
            .send()
            .await
            .map_err(|error| ApiError::NetworkError(format!("{error} | url={page_url}")))?;
        let status = response.status();
        if !status.is_success() {
            return Err(ApiError::ServerError(status.as_u16()));
        }
        let content_type = response
            .headers()
            .get(reqwest::header::CONTENT_TYPE)
            .and_then(|v| v.to_str().ok())
            .unwrap_or("<missing>")
            .to_owned();
        let body = response
            .text()
            .await
            .map_err(|error| ApiError::ParseError(format!("{error} | url={page_url}")))?;
        let page: ListPage<T> =
            serde_json::from_str(body.trim_start_matches('\u{feff}')).map_err(|error| {
                ApiError::ParseError(format!(
                    "{error} | status={status} | content_type={content_type} | url={page_url}"
                ))
            })?;
        let more = pagination.has_more(number, &page)?;
        records.extend(page.items);
        if !more {
            return Ok(records);
        }
        number += 1;
    }
}

// API client trait for easy mocking during tests
#[allow(dead_code)]
#[async_trait::async_trait(?Send)]
pub trait ApiClient {
    async fn get_paragraphs(&self) -> ApiResult<ParagraphData>;
    async fn get_chapters(&self) -> ApiResult<ChapterData>;
    async fn get_paragraph_by_id(&self, id: &str) -> ApiResult<Paragraph>;
    async fn update_paragraph(&self, paragraph: &Paragraph) -> ApiResult<()>;
}

// Real HTTP client implementation
#[allow(dead_code)]
pub struct HttpApiClient {
    client: reqwest::Client,
}

#[allow(dead_code)]
impl HttpApiClient {
    pub fn new() -> Self {
        Self {
            client: reqwest::Client::new(),
        }
    }
}

#[async_trait::async_trait(?Send)]
impl ApiClient for HttpApiClient {
    async fn get_paragraphs(&self) -> ApiResult<ParagraphData> {
        let url = format!("{}{}", base_api_url(), PARAGRAPHS);

        let items = get_all_records(&self.client, &url).await?;
        Ok(ParagraphData { items })
    }

    async fn get_chapters(&self) -> ApiResult<ChapterData> {
        let url = format!("{}{}", base_api_url(), CHAPTERS);

        let items = get_all_records(&self.client, &url).await?;
        Ok(ChapterData { items })
    }

    async fn get_paragraph_by_id(&self, id: &str) -> ApiResult<Paragraph> {
        let paragraphs = self.get_paragraphs().await?;

        paragraphs
            .items
            .into_iter()
            .find(|p| p.id == id)
            .ok_or(ApiError::NotFound)
    }

    async fn update_paragraph(&self, paragraph: &Paragraph) -> ApiResult<()> {
        let url = format!("{}{}/{}", base_api_url(), PARAGRAPHS, paragraph.id);

        let response = self
            .client
            .put(&url)
            .json(paragraph)
            .send()
            .await
            .map_err(|e| ApiError::NetworkError(e.to_string()))?;

        if !response.status().is_success() {
            return Err(ApiError::ServerError(response.status().as_u16()));
        }

        Ok(())
    }
}

// Mock client for testing
#[allow(dead_code)]
pub struct MockApiClient {
    pub paragraphs: Vec<Paragraph>,
    pub chapters: Vec<Chapter>,
    pub should_fail: bool,
}

#[allow(dead_code)]
impl MockApiClient {
    pub fn new() -> Self {
        Self {
            paragraphs: Vec::new(),
            chapters: Vec::new(),
            should_fail: false,
        }
    }

    pub fn with_paragraphs(mut self, paragraphs: Vec<Paragraph>) -> Self {
        self.paragraphs = paragraphs;
        self
    }

    pub fn with_chapters(mut self, chapters: Vec<Chapter>) -> Self {
        self.chapters = chapters;
        self
    }

    pub fn with_failure(mut self) -> Self {
        self.should_fail = true;
        self
    }
}

#[cfg(test)]
#[async_trait::async_trait(?Send)]
impl ApiClient for MockApiClient {
    async fn get_paragraphs(&self) -> ApiResult<ParagraphData> {
        if self.should_fail {
            return Err(ApiError::NetworkError("Mock network error".to_string()));
        }

        Ok(ParagraphData {
            items: self.paragraphs.clone(),
        })
    }

    async fn get_chapters(&self) -> ApiResult<ChapterData> {
        if self.should_fail {
            return Err(ApiError::NetworkError("Mock network error".to_string()));
        }

        Ok(ChapterData {
            items: self.chapters.clone(),
        })
    }

    async fn get_paragraph_by_id(&self, id: &str) -> ApiResult<Paragraph> {
        if self.should_fail {
            return Err(ApiError::NetworkError("Mock network error".to_string()));
        }

        self.paragraphs
            .iter()
            .find(|p| p.id == id)
            .cloned()
            .ok_or(ApiError::NotFound)
    }

    async fn update_paragraph(&self, _paragraph: &Paragraph) -> ApiResult<()> {
        if self.should_fail {
            return Err(ApiError::NetworkError("Mock network error".to_string()));
        }
        Ok(())
    }
}

#[cfg(test)]
mod pagination_tests {
    use super::{ListPage, Pagination};

    fn page(number: usize, count: usize) -> ListPage<()> {
        ListPage {
            items: vec![(); count],
            page: Some(number),
            per_page: Some(2),
            total_items: Some(3),
            total_pages: Some(2),
        }
    }

    #[test]
    fn accepts_complete_and_legacy_responses() {
        let mut pages = Pagination::default();
        assert!(pages.has_more(1, &page(1, 2)).unwrap());
        assert!(!pages.has_more(2, &page(2, 1)).unwrap());
        for body in [
            r#"{"items":[]}"#,
            r#"{"items":[],"page":1,"totalPages":0,"totalItems":0,"perPage":30}"#,
            r#"{"items":[],"page":1,"totalPages":1,"totalItems":0,"perPage":30}"#,
        ] {
            let empty: ListPage<()> = serde_json::from_str(body).unwrap();
            assert!(!Pagination::default().has_more(1, &empty).unwrap());
        }
    }

    #[test]
    fn rejects_missing_repeated_or_inconsistent_pages() {
        let mut pages = Pagination::default();
        assert!(pages.has_more(1, &page(1, 2)).unwrap());
        assert!(pages.has_more(2, &page(1, 2)).is_err());
        assert!(pages.has_more(2, &page(2, 0)).is_err());
        let mut changed = page(2, 2);
        changed.total_items = Some(4);
        assert!(pages.has_more(2, &changed).is_err());
        changed.per_page = Some(0);
        assert!(pages.has_more(2, &changed).is_err());
        changed.per_page = None;
        assert!(pages.has_more(2, &changed).is_err());
    }
}
