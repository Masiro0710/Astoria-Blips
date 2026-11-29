const app = document.getElementById('app');
const elements = {
    title: document.getElementById('title'),
    shopName: document.getElementById('shop-name'),
    statusHeading: document.getElementById('status-heading'),
    statusLabel: document.getElementById('status-label'),
    statusName: document.getElementById('status-name'),
    statusDescription: document.getElementById('status-description'),
    toggle: document.getElementById('status-toggle'),
    toggleText: document.getElementById('toggle-text'),
    birdyHeading: document.getElementById('birdy-heading'),
    birdyLabel: document.getElementById('birdy-label'),
    birdyHint: document.getElementById('birdy-hint'),
    birdyUsername: document.getElementById('birdy-username'),
    messagesHeading: document.getElementById('messages-heading'),
    openLabel: document.getElementById('open-label'),
    closeLabel: document.getElementById('close-label'),
    openMessage: document.getElementById('open-message'),
    closeMessage: document.getElementById('close-message'),
    messageHint: document.getElementById('message-hint'),
    saveButton: document.getElementById('save-button'),
    saveStatus: document.getElementById('save-status'),
    cancelButton: document.getElementById('cancel-button'),
    closeButton: document.getElementById('close-button')
};

let locale = {};
let currentState = false;

// Keep the NUI hidden until the client explicitly requests the menu.
app.hidden = true;

function postNui(name, data = {}) {
    return fetch(`https://${GetParentResourceName()}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data)
    }).then(response => response.json()).catch(() => ({}));
}

function applyLocale(strings = {}) {
    locale = strings;
    elements.title.textContent = strings.title || 'Shop Management';
    document.getElementById('status-heading').textContent = strings.section_status || 'Shop Status';
    elements.statusName.textContent = strings.status || 'Business status';
    elements.statusDescription.textContent = strings.status_description || '';
    elements.birdyHeading.textContent = strings.section_birdy || 'Birdy Integration';
    elements.birdyLabel.textContent = strings.birdy_username || 'Birdy Account ID';
    elements.birdyHint.textContent = strings.birdy_hint || '';
    elements.messagesHeading.textContent = strings.section_messages || 'Post Content';
    elements.openLabel.textContent = strings.open_message || 'Opening post';
    elements.closeLabel.textContent = strings.close_message || 'Closing post';
    elements.messageHint.textContent = strings.message_hint || '';
    elements.saveButton.textContent = strings.save || 'Save Settings';
    elements.cancelButton.textContent = strings.close || 'Close';
}

function setStatus(isOpen) {
    currentState = isOpen === true;
    elements.toggle.setAttribute('aria-checked', String(currentState));
    elements.toggleText.textContent = currentState ? (locale.on || 'ON') : (locale.off || 'OFF');
    elements.statusLabel.textContent = currentState ? (locale.open || 'Open') : (locale.closed || 'Preparing');
    elements.statusLabel.classList.toggle('is-open', currentState);
}

function openMenu(data, strings) {
    applyLocale(strings);
    elements.shopName.textContent = data.label || data.jobName || '';
    elements.birdyUsername.value = data.birdyUsername || '';
    elements.openMessage.value = data.openMessage || '';
    elements.closeMessage.value = data.closeMessage || '';
    elements.saveStatus.textContent = '';
    setStatus(data.isOpen);
    app.hidden = false;
}

function closeMenu() {
    app.hidden = true;
    postNui('close');
}

elements.toggle.addEventListener('click', () => {
    const nextState = !currentState;
    postNui('setShopState', { isOpen: nextState });
});

elements.saveButton.addEventListener('click', async () => {
    elements.saveButton.disabled = true;
    elements.saveButton.textContent = locale.saving || 'Saving...';
    const result = await postNui('saveSettings', {
        birdyUsername: elements.birdyUsername.value,
        openMessage: elements.openMessage.value,
        closeMessage: elements.closeMessage.value
    });
    elements.saveButton.disabled = false;
    elements.saveButton.textContent = locale.save || 'Save Settings';
    if (!result || !result.success) {
        elements.saveStatus.textContent = '';
    }
});

elements.cancelButton.addEventListener('click', closeMenu);
elements.closeButton.addEventListener('click', closeMenu);

window.addEventListener('message', event => {
    const message = event.data || {};
    if (message.action === 'open') openMenu(message.data || {}, message.locale || {});
    if (message.action === 'close') app.hidden = true;
    if (message.action === 'state') setStatus(message.isOpen);
    if (message.action === 'settingsSaved') {
        const settings = message.settings || {};
        elements.birdyUsername.value = settings.birdyUsername || '';
        elements.openMessage.value = settings.openMessage || '';
        elements.closeMessage.value = settings.closeMessage || '';
        elements.saveStatus.textContent = locale.saved || 'Saved';
    }
});

window.addEventListener('keydown', event => {
    if (event.key === 'Escape' && !app.hidden) closeMenu();
});
