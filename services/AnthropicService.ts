export type PlatformId = 'instagram' | 'youtube' | 'x';
export type CaptureMode = 'photo' | 'video' | 'reel';

export interface GeneratedPost {
  platform: PlatformId;
  caption: string;
  hashtags: string[];
  callToAction: string;
  title?: string;
  description?: string;
}

const PLATFORM_META: Record<PlatformId, { label: string; icon: string; color: string; hashtagLimit: number }> = {
  instagram: { label: 'Instagram', icon: '📸', color: '#E1306C', hashtagLimit: 28 },
  youtube:   { label: 'YouTube',   icon: '▶️', color: '#FF0000', hashtagLimit: 12 },
  x:         { label: 'X (Twitter)', icon: '✕', color: '#ffffff', hashtagLimit: 4 },
};
export { PLATFORM_META };

const SYSTEM_PROMPT = `You are an elite social media content strategist and copywriter with 10 years of experience growing viral accounts across Instagram, YouTube, and X (Twitter). You have helped creators gain millions of followers.

Your expertise:
- Magnetic scroll-stopping captions with emotional hooks
- SEO-optimised YouTube titles and descriptions
- Trending niche-specific hashtags that maximise reach
- Platform-native tone: aesthetic for Instagram, educational/entertaining for YouTube, punchy/witty for X
- Irresistible CTAs that drive saves, comments, shares, and subscriptions
- Deep visual analysis: subject, mood, lighting, setting, emotion, aesthetic

Always produce content that feels authentic, on-trend, and platform-native.`;

function buildPrompt(platform: PlatformId, mode: CaptureMode): string {
  const mediaLabel = mode === 'photo' ? 'photo' : mode === 'reel' ? 'short-form reel/video' : 'video';
  switch (platform) {
    case 'instagram':
      return `Analyse this ${mediaLabel} and generate a viral Instagram post. Return ONLY valid JSON (no markdown fences):
{"caption":"engaging caption 125-150 words with storytelling hook in first line, use \\n for line breaks","hashtags":["tag1","tag2"](25-28 trending hashtags mix niche/broad/branded, no # prefix),"call_to_action":"one compelling CTA (save/comment/share/follow)"}`;
    case 'youtube':
      return `Analyse this ${mediaLabel} and generate a viral YouTube post. Return ONLY valid JSON:
{"title":"SEO clickbait-worthy title under 70 chars with power word or number","description":"200-300 word description with timestamps placeholder and keywords naturally embedded","hashtags":["tag1","tag2"](10-12 SEO tags no # prefix),"call_to_action":"subscribe + comment prompt"}`;
    case 'x':
      return `Analyse this ${mediaLabel} and generate a viral X (Twitter) post. Return ONLY valid JSON:
{"caption":"punchy tweet under 240 chars starting with a hook, use \\n for line breaks","hashtags":["tag1","tag2","tag3"](max 3-4 trending hashtags no # prefix),"call_to_action":""}`;
  }
}

function extractJSON(text: string): string {
  // Strip any ```json ... ``` wrapper
  const fenced = text.match(/```(?:json)?\s*([\s\S]*?)```/);
  if (fenced) return fenced[1].trim();
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start !== -1 && end !== -1) return text.slice(start, end + 1);
  return text;
}

function parsePost(text: string, platform: PlatformId): GeneratedPost {
  const json = JSON.parse(extractJSON(text));
  const hashtags: string[] = (json.hashtags ?? []).slice(0, PLATFORM_META[platform].hashtagLimit);
  return {
    platform,
    caption: json.caption ?? '',
    hashtags,
    callToAction: json.call_to_action ?? '',
    title: json.title,
    description: json.description,
  };
}

// Resize image before sending to stay within API limits
async function resizeDataURL(dataUrl: string, maxPx = 1568): Promise<string> {
  return new Promise((resolve) => {
    const img = new Image();
    img.onload = () => {
      const max = Math.max(img.width, img.height);
      if (max <= maxPx) { resolve(dataUrl); return; }
      const scale = maxPx / max;
      const canvas = document.createElement('canvas');
      canvas.width = Math.round(img.width * scale);
      canvas.height = Math.round(img.height * scale);
      canvas.getContext('2d')!.drawImage(img, 0, 0, canvas.width, canvas.height);
      resolve(canvas.toDataURL('image/jpeg', 0.85));
    };
    img.src = dataUrl;
  });
}

export async function generatePosts(
  imageDataUrl: string | null,
  platforms: PlatformId[],
  mode: CaptureMode,
  apiKey: string,
): Promise<GeneratedPost[]> {
  const resized = imageDataUrl ? await resizeDataURL(imageDataUrl) : null;
  const base64 = resized ? resized.split(',')[1] : null;

  const results = await Promise.all(
    platforms.map(async (platform) => {
      const prompt = buildPrompt(platform, mode);
      const content: object[] = [];

      if (base64) {
        content.push({ type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: base64 } });
      }
      content.push({ type: 'text', text: prompt });

      const response = await fetch('https://api.anthropic.com/v1/messages', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
          'anthropic-dangerous-direct-browser-access': 'true',
        },
        body: JSON.stringify({
          model: 'claude-opus-4-7',
          max_tokens: 1024,
          system: SYSTEM_PROMPT,
          messages: [{ role: 'user', content }],
        }),
      });

      if (!response.ok) {
        const err = await response.text();
        throw new Error(`API error ${response.status}: ${err}`);
      }

      const data = await response.json();
      const text: string = data.content?.[0]?.text ?? '';
      return parsePost(text, platform);
    })
  );

  return results;
}

// Mock data for demo when no API key is configured
export function getMockPosts(platforms: PlatformId[]): GeneratedPost[] {
  const mocks: Record<PlatformId, GeneratedPost> = {
    instagram: {
      platform: 'instagram',
      caption: `That golden hour light hitting different today ✨\n\nSometimes you need to stop, breathe, and let the moment soak in. Life moves fast — but beauty is always there if you slow down enough to notice it.\n\nThis one frame captured everything I've been feeling lately. The warmth. The stillness. The quiet confidence of knowing exactly where you're supposed to be.\n\nDrop a 🔥 if this hits home.`,
      hashtags: ['goldenhour','contentcreator','lifestyleblogger','aestheticvibes','viralcontent','explorepage','instagood','photooftheday','reelsindia','trendingnow','creativelife','moodoftheday','visualstorytelling','authenticlife','sunsetvibes','dailyinspiration','contentcreation','instadaily','igdaily','createeveryday'],
      callToAction: 'Save this for your mood board & follow for daily inspiration 🙌',
    },
    youtube: {
      platform: 'youtube',
      title: '5 Things This Moment Taught Me About Life (emotional)',
      description: `In this video, I'm sharing a raw and honest moment that completely changed how I see the world.\n\n📍 Timestamps:\n0:00 - Intro\n0:45 - The moment that started it all\n2:30 - What I learned about slowing down\n4:15 - The mindset shift you need\n6:00 - How to apply this to your life\n\nI've been on this content journey for a while now and THIS is the video I wish existed when I was starting out. No filters, no highlights — just real talk about presence, gratitude, and living with intention.\n\nIf you've been feeling stuck or overwhelmed, this one's for you.\n\n🔔 Subscribe and hit the bell so you never miss a video!\n👇 Comment below: What moment changed YOUR perspective?\n\n#motivation #lifelessons #contentcreator`,
      hashtags: ['motivation','lifelessons','contentcreator','mindset','selfimprovement','youtube','viral','trending','lifestyle','personaldevelopment'],
      callToAction: '🔔 Subscribe & comment your biggest takeaway below!',
    },
    x: {
      platform: 'x',
      caption: `Some moments don't need a caption.\n\nBut I'll say this — slow down.\nYou're missing more than you know.\n\n🧵 A thread on what this photo taught me about presence:`,
      hashtags: ['mindset','contentcreator','viral'],
      callToAction: '',
    },
  };
  return platforms.map((p) => mocks[p]);
}
