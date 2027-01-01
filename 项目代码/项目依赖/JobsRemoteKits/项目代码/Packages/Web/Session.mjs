// Each sharing device owns a private instance. No handles leave this process.
export class ScreenSession {
    #api
    #handle
    #clock

    static async open(bytes, clock = () => performance.now()) {
        const {instance} = await WebAssembly.instantiate(bytes)
        return new ScreenSession(instance.exports, clock)
    }
    constructor(api, clock) {
        this.#api = api
        this.#clock = clock
        this.#handle = api.jr_new()
        if (!this.#handle) throw Error('会话资源不足')
    }
    get state() { return this.#api.jr_state(this.#handle, this.#clock()) }
    start() { return !!this.#api.jr_start(this.#handle) }
    request() { return !!this.#api.jr_request(this.#handle) }
    grant(duration = 30000) {
        return this.#api.jr_grant(this.#handle, this.#clock(), duration) >>> 0
    }
    deny() { return !!this.#api.jr_deny(this.#handle) }
    revoke() { return !!this.#api.jr_revoke(this.#handle) }
    stop() { return !!this.#api.jr_stop(this.#handle) }
    dispose() {
        if (!this.#handle) return
        this.stop()
        this.#api.jr_free(this.#handle)
        this.#handle = 0
    }
    point(event, element, width, height) {
        const r = element.getBoundingClientRect()
        const scale = Math.min(r.width / width, r.height / height)
        const x = this.#api.jr_map(event.clientX - r.left - (r.width - width*scale)/2, width*scale)
        const y = this.#api.jr_map(event.clientY - r.top - (r.height - height*scale)/2, height*scale)
        return x < 0 || y < 0 ? null : {x, y}
    }
    accept({grant, sequence, x, y}, width, height) {
        const valid = n => Number.isInteger(n) && n > 0 && n <= 0xffffffff
        if (![grant, sequence, width, height].every(valid) ||
            !Number.isFinite(x) || !Number.isFinite(y)) return null
        const px = this.#api.jr_pixel(x, width), py = this.#api.jr_pixel(y, height)
        if (px < 0 || py < 0 || !this.#api.jr_accept(this.#handle, grant, sequence, this.#clock())) return null
        return {x:px, y:py}
    }
}
